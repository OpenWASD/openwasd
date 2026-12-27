import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../models/openwasd_models.dart';

/// Connects to the local `openwasd-engine` Rust daemon over WebSocket (`ws://127.0.0.1:41937`),
/// auto-launching the bundled engine binary when available.
class EngineClient extends ChangeNotifier {
  static const int defaultPort = 41937;

  final int port;
  final bool autoConnect;

  WebSocketChannel? _channel;
  StreamSubscription? _sub;
  Process? _engineProcess;
  Timer? _reconnectTimer;
  bool _disposed = false;

  bool connected = false;
  bool remapEnabled = false;
  bool _pendingStop = false;
  String? lastError;

  SystemHealthModel health = const SystemHealthModel(
    os: 'windows',
    virtualGamepadAvailable: false,
    virtualGamepadDriver: 'ViGEmBus (Xbox 360)',
    setupSteps: [
      'Start openwasd-engine or launch the bundled OpenWASD desktop app.',
    ],
  );

  List<DeviceInfo> devices = const [
    DeviceInfo(
      id: 'sim-stadia-01',
      name: 'Google Stadia Controller (Virtual Test Pad)',
      vendorId: 0x18D1,
      productId: 0x9400,
      kind: 'google_stadia',
      connection: 'virtual',
      connected: true,
      isSimulated: true,
    ),
  ];

  List<RemapProfileModel> profiles = const [
    RemapProfileModel(
      id: 'preset-xbox360',
      name: 'Xbox 360 Controller',
      description:
          'Converts your connected controller 1:1 into a native Xbox 360 controller so Steam, Xbox PC (Game Pass), and Windows games recognize it out of the box.',
      target: 'xbox360',
    ),
    RemapProfileModel(
      id: 'preset-universal-ds4',
      name: 'DualShock Controller',
      description:
          'Emulates a Sony DualShock 4 controller layout for PlayStation button prompts and Remote Play.',
      target: 'dual_shock4',
    ),
    RemapProfileModel(
      id: 'preset-switch',
      name: 'Switch Controller',
      description:
          'Converts your controller to Nintendo Switch button layout (A↔B, X↔Y) over XInput/uinput.',
      target: 'xbox360',
    ),
    RemapProfileModel(
      id: 'preset-steam-kb-mouse',
      name: 'Keyboard & Mouse',
      description:
          'Maps left stick to WASD, right stick to Mouse, and triggers to Left/Right Click.',
      target: 'keyboard_mouse',
    ),
  ];

  String selectedDeviceId = 'sim-stadia-01';
  String activeProfileId = 'preset-xbox360';

  ControllerInputState inputState = const ControllerInputState();
  VirtualOutputFrame outputFrame = const VirtualOutputFrame();

  EngineClient({this.port = defaultPort, this.autoConnect = true}) {
    if (autoConnect) {
      unawaited(startAndConnect());
    }
  }

  List<DeviceInfo> get physicalDevices => devices.where((d) => !d.isSimulated).toList();

  DeviceInfo? get simulatedDevice {
    for (final d in devices) {
      if (d.isSimulated) return d;
    }
    return null;
  }

  DeviceInfo get selectedDevice => devices.firstWhere(
        (d) => d.id == selectedDeviceId,
        orElse: () => devices.first,
      );

  RemapProfileModel get activeProfile => profiles.firstWhere(
        (p) => p.id == activeProfileId,
        orElse: () => profiles.first,
      );

  Future<void> startAndConnect() async {
    await _tryConnect();
    if (!connected) {
      await _trySpawnEngine();
      // Give Windows Defender / cold start a brief window before falling back to the reconnect timer
      for (var attempt = 0; attempt < 4 && !connected && !_disposed; attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        await _tryConnect();
      }
    }
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (!connected && !_disposed) {
        if (_engineProcess == null) {
          await _trySpawnEngine();
          await Future<void>.delayed(const Duration(milliseconds: 350));
        }
        await _tryConnect();
      }
    });
  }

  Future<void> _trySpawnEngine() async {
    if (kIsWeb || _engineProcess != null) return;
    final binName = Platform.isWindows ? 'openwasd-engine.exe' : 'openwasd-engine';
    final sep = Platform.pathSeparator;
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final cwd = Directory.current.path;
    final candidates = [
      '$exeDir$sep$binName',
      '$cwd$sep$binName',
      '$cwd$sep..${sep}engine${sep}target${sep}release$sep$binName',
      '$cwd$sep..${sep}engine${sep}target${sep}debug$sep$binName',
    ];
    for (final path in candidates) {
      if (File(path).existsSync()) {
        try {
          final proc = await Process.start(path, ['--port', '$port']);
          _engineProcess = proc;
          // Drain stdout/stderr so Windows' 4 KB pipe buffer never fills up and freezes the engine
          unawaited(proc.stdout.drain<void>());
          unawaited(proc.stderr.drain<void>());
          unawaited(proc.exitCode.then((_) {
            if (_engineProcess == proc) {
              _engineProcess = null;
            }
          }));
          return;
        } catch (_) {}
      }
    }
  }

  Future<void> _tryConnect() async {
    if (_disposed) return;
    try {
      final ch = WebSocketChannel.connect(Uri.parse('ws://127.0.0.1:$port'));
      await ch.ready.timeout(const Duration(milliseconds: 900));
      _channel = ch;
      connected = true;
      lastError = null;
      notifyListeners();

      _sub?.cancel();
      _sub = ch.stream.listen(
        _onMessage,
        onError: (_) => _handleDisconnect(),
        onDone: _handleDisconnect,
      );
      _send({'cmd': 'get_snapshot'});
    } catch (_) {
      connected = false;
    }
  }

  void _handleDisconnect() {
    if (_disposed) return;
    connected = false;
    _channel = null;
    notifyListeners();
  }

  void _onMessage(dynamic raw) {
    if (raw is! String) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final ev = decoded['event'] as String?;
      if (ev == 'snapshot') {
        health = SystemHealthModel.fromJson(Map<String, dynamic>.from(decoded['health'] as Map));
        devices = (decoded['devices'] as List)
            .map((e) => DeviceInfo.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        profiles = (decoded['profiles'] as List)
            .map((e) => RemapProfileModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        selectedDeviceId = decoded['selected_device_id'] as String? ?? selectedDeviceId;
        activeProfileId = decoded['active_profile_id'] as String? ?? activeProfileId;
        final serverRemap = decoded['remap_enabled'] as bool? ?? false;
        if (_pendingStop && !serverRemap) {
          _pendingStop = false;
        }
        remapEnabled = _pendingStop ? false : serverRemap;
        lastError = decoded['last_error'] as String?;
        if (!remapEnabled) {
          if (!selectedDevice.isSimulated) {
            inputState = const ControllerInputState();
          }
          outputFrame = const VirtualOutputFrame();
        }
        notifyListeners();
      } else if (ev == 'telemetry') {
        if (_pendingStop) {
          return;
        }
        remapEnabled = decoded['remap_enabled'] as bool? ?? remapEnabled;
        if (remapEnabled || selectedDevice.isSimulated) {
          inputState =
              ControllerInputState.fromJson(Map<String, dynamic>.from(decoded['input'] as Map));
        } else {
          inputState = const ControllerInputState();
        }
        outputFrame = remapEnabled
            ? VirtualOutputFrame.fromJson(Map<String, dynamic>.from(decoded['output'] as Map))
            : const VirtualOutputFrame();
        notifyListeners();
      } else if (ev == 'error') {
        lastError = decoded['message'] as String?;
        notifyListeners();
      }
    } catch (_) {}
  }

  void _send(Map<String, dynamic> payload) {
    if (_channel != null && connected) {
      _channel!.sink.add(jsonEncode(payload));
    }
  }

  void scanDevices() => _send({'cmd': 'scan_devices'});

  void selectDevice(String deviceId) {
    selectedDeviceId = deviceId;
    notifyListeners();
    _send({'cmd': 'select_device', 'device_id': deviceId});
  }

  void selectProfile(String profileId) {
    activeProfileId = profileId;
    notifyListeners();
    _send({'cmd': 'select_profile', 'profile_id': profileId});
  }

  /// Selects a target controller profile and starts converting immediately.
  void convertToProfile(String profileId) {
    _pendingStop = false;
    activeProfileId = profileId;
    remapEnabled = true;
    notifyListeners();
    _send({'cmd': 'select_profile', 'profile_id': profileId});
    _send({'cmd': 'set_remap_enabled', 'enabled': true});
  }

  void setRemapEnabled(bool enabled) {
    _pendingStop = !enabled && connected;
    remapEnabled = enabled;
    if (!enabled) {
      if (!selectedDevice.isSimulated) {
        inputState = const ControllerInputState();
      }
      outputFrame = const VirtualOutputFrame();
    }
    notifyListeners();
    _send({'cmd': 'set_remap_enabled', 'enabled': enabled});
  }

  void updateSimulatedInput(ControllerInputState next) {
    inputState = next;
    if (!connected) {
      outputFrame = VirtualOutputFrame(
        gamepadButtons: activeProfile.target == 'keyboard_mouse' ? const {} : next.buttons,
        leftStickX: next.leftStickX,
        leftStickY: next.leftStickY,
        rightStickX: next.rightStickX,
        rightStickY: next.rightStickY,
        leftTrigger: next.leftTrigger,
        rightTrigger: next.rightTrigger,
        heldKeys: activeProfile.target == 'keyboard_mouse' &&
                next.buttons.contains(LogicalButton.south)
            ? const {'space'}
            : const {},
      );
    }
    notifyListeners();
    _send({'cmd': 'set_simulated_input', 'input': next.toJson()});
  }

  void resetSimulatedInput() {
    updateSimulatedInput(const ControllerInputState());
    _send({'cmd': 'reset_simulated_input'});
  }

  /// Cleanly halts virtual controller output and stops the bundled engine before window close.
  void shutdownEngine() {
    if (remapEnabled) {
      setRemapEnabled(false);
    }
    _reconnectTimer?.cancel();
    _sub?.cancel();
    _channel?.sink.close();
    _engineProcess?.kill();
    _engineProcess = null;
  }

  @override
  void dispose() {
    _disposed = true;
    shutdownEngine();
    super.dispose();
  }
}
