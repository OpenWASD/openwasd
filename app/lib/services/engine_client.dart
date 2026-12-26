import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../models/openwasd_models.dart';

/// Connects to the local `openwasd-engine` Rust daemon over WebSocket (`ws://127.0.0.1:41937`),
/// auto-launching the bundled engine binary when available, and gracefully providing a
/// standalone local preview state when offline or inside widget tests.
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
  String? lastError;

  SystemHealthModel health = const SystemHealthModel(
    os: 'windows',
    virtualGamepadAvailable: false,
    virtualGamepadDriver: 'ViGEmBus (Xbox 360 / DualShock 4)',
    deviceHidingAvailable: false,
    deviceHidingDriver: 'HidHide (Nefarius)',
    keyboardMouseAvailable: true,
    warnings: ['Connecting to OpenWASD Engine...'],
    setupSteps: [
      'Start openwasd-engine or launch the bundled OpenWASD desktop app.',
    ],
  );

  List<DeviceInfo> devices = [
    const DeviceInfo(
      id: 'sim-stadia-01',
      name: 'Google Stadia Controller (Virtual Test Pad)',
      vendorId: 0x18D1,
      productId: 0x9400,
      kind: 'google_stadia',
      connection: 'virtual',
      connected: true,
      isSimulated: true,
      batteryPercent: 92,
    ),
  ];

  List<RemapProfileModel> profiles = _builtInFallbackProfiles();
  String selectedDeviceId = 'sim-stadia-01';
  String activeProfileId = 'preset-stadia-xbox360';

  ControllerInputState inputState = const ControllerInputState();
  VirtualOutputFrame outputFrame = const VirtualOutputFrame();

  EngineClient({this.port = defaultPort, this.autoConnect = true}) {
    if (autoConnect) {
      unawaited(startAndConnect());
    }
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
      await Future<void>.delayed(const Duration(milliseconds: 450));
      await _tryConnect();
    }
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!connected && !_disposed) {
        unawaited(_tryConnect());
      }
    });
  }

  Future<void> _trySpawnEngine() async {
    if (kIsWeb) return;
    final binName = Platform.isWindows ? 'openwasd-engine.exe' : 'openwasd-engine';
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    final candidates = [
      '$exeDir${Platform.pathSeparator}$binName',
      '${Directory.current.path}${Platform.pathSeparator}$binName',
      '${Directory.current.path}${Platform.pathSeparator}..${Platform.pathSeparator}engine${Platform.pathSeparator}target${Platform.pathSeparator}release${Platform.pathSeparator}$binName',
      '${Directory.current.path}${Platform.pathSeparator}..${Platform.pathSeparator}engine${Platform.pathSeparator}target${Platform.pathSeparator}debug${Platform.pathSeparator}$binName',
    ];
    for (final path in candidates) {
      if (File(path).existsSync()) {
        try {
          _engineProcess = await Process.start(path, ['--port', '$port']);
          return;
        } catch (_) {}
      }
    }
  }

  Future<void> _tryConnect() async {
    if (_disposed) return;
    try {
      final uri = Uri.parse('ws://127.0.0.1:$port');
      final ch = WebSocketChannel.connect(uri);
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
        remapEnabled = decoded['remap_enabled'] as bool? ?? false;
        lastError = decoded['last_error'] as String?;
        notifyListeners();
      } else if (ev == 'telemetry') {
        remapEnabled = decoded['remap_enabled'] as bool? ?? remapEnabled;
        inputState =
            ControllerInputState.fromJson(Map<String, dynamic>.from(decoded['input'] as Map));
        outputFrame =
            VirtualOutputFrame.fromJson(Map<String, dynamic>.from(decoded['output'] as Map));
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

  void setRemapEnabled(bool enabled) {
    remapEnabled = enabled;
    notifyListeners();
    _send({'cmd': 'set_remap_enabled', 'enabled': enabled});
  }

  void saveProfile(RemapProfileModel profile) {
    final idx = profiles.indexWhere((p) => p.id == profile.id);
    if (idx >= 0) {
      profiles[idx] = profile;
    } else {
      profiles = [...profiles, profile];
    }
    notifyListeners();
    _send({'cmd': 'save_profile', 'profile': profile.toJson()});
  }

  void deleteProfile(String profileId) {
    if (profiles.length <= 1) return;
    profiles = profiles.where((p) => p.id != profileId).toList();
    if (activeProfileId == profileId) {
      activeProfileId = profiles.first.id;
    }
    notifyListeners();
    _send({'cmd': 'delete_profile', 'profile_id': profileId});
  }

  void updateSimulatedInput(ControllerInputState next) {
    inputState = next;
    if (!connected) {
      // Lightweight local preview evaluation when running offline/in tests
      outputFrame = _evaluatePreviewFrame(activeProfile, next);
    }
    notifyListeners();
    _send({'cmd': 'set_simulated_input', 'input': next.toJson()});
  }

  void resetSimulatedInput() {
    updateSimulatedInput(const ControllerInputState());
    _send({'cmd': 'reset_simulated_input'});
  }

  VirtualOutputFrame _evaluatePreviewFrame(RemapProfileModel profile, ControllerInputState inp) {
    var activeLayer = 0;
    final base = profile.layerAt(0);
    for (final entry in base.buttons.entries) {
      if (inp.buttons.contains(entry.key)) {
        for (final act in entry.value.actions) {
          if (act.type == 'shift_layer' && act.layer != null) {
            activeLayer = act.layer!;
          }
        }
      }
    }
    final layer = profile.layerAt(activeLayer);
    final outBtns = <String>{};
    final outKeys = <String>{};
    final outMouse = <String>{};
    for (final b in inp.buttons) {
      final binding = layer.buttons[b] ?? base.buttons[b];
      if (binding == null) {
        outBtns.add(b);
        continue;
      }
      for (final a in binding.actions) {
        if (a.type == 'gamepad_button' && a.button != null) outBtns.add(a.button!);
        if (a.type == 'key' && a.key != null) outKeys.add(a.key!);
        if (a.type == 'key_chord' && a.keys != null) outKeys.addAll(a.keys!);
        if (a.type == 'mouse_button' && a.button != null) outMouse.add(a.button!);
      }
    }
    return VirtualOutputFrame(
      activeLayer: activeLayer,
      gamepadButtons: outBtns,
      leftStickX: inp.leftStickX,
      leftStickY: inp.leftStickY,
      rightStickX: inp.rightStickX,
      rightStickY: inp.rightStickY,
      leftTrigger: inp.leftTrigger,
      rightTrigger: inp.rightTrigger,
      heldKeys: outKeys,
      heldMouseButtons: outMouse,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _sub?.cancel();
    _channel?.sink.close();
    _engineProcess?.kill();
    super.dispose();
  }

  static List<RemapProfileModel> _builtInFallbackProfiles() {
    final standardButtons = <String, ButtonBindingModel>{
      for (final b in [
        LogicalButton.south,
        LogicalButton.east,
        LogicalButton.west,
        LogicalButton.north,
        LogicalButton.leftBumper,
        LogicalButton.rightBumper,
        LogicalButton.back,
        LogicalButton.start,
        LogicalButton.guide,
        LogicalButton.leftStick,
        LogicalButton.rightStick,
        LogicalButton.dpadUp,
        LogicalButton.dpadDown,
        LogicalButton.dpadLeft,
        LogicalButton.dpadRight,
      ])
        b: ButtonBindingModel(
          actions: [OutputActionModel(type: 'gamepad_button', button: b)],
        ),
      LogicalButton.assistant: const ButtonBindingModel(
        actions: [OutputActionModel(type: 'shift_layer', layer: 1, toggle: false)],
        label: 'Hold: Desktop/Mouse Shift',
      ),
      LogicalButton.capture: const ButtonBindingModel(
        actions: [OutputActionModel(type: 'key', key: 'f12')],
        label: 'Screenshot (F12)',
      ),
    };

    const shift1Buttons = <String, ButtonBindingModel>{
      LogicalButton.south: ButtonBindingModel(
        actions: [OutputActionModel(type: 'mouse_button', button: 'left')],
        label: 'Left Click',
      ),
      LogicalButton.east: ButtonBindingModel(
        actions: [OutputActionModel(type: 'mouse_button', button: 'right')],
        label: 'Right Click',
      ),
      LogicalButton.dpadUp: ButtonBindingModel(
        actions: [OutputActionModel(type: 'key', key: 'volume_up')],
      ),
      LogicalButton.dpadDown: ButtonBindingModel(
        actions: [OutputActionModel(type: 'key', key: 'volume_down')],
      ),
    };

    return [
      RemapProfileModel(
        id: 'preset-stadia-xbox360',
        name: 'Google Stadia → Xbox 360 (Universal)',
        description:
            'Turns a Bluetooth or USB Google Stadia Controller into a native Xbox 360 gamepad for every PC game. Hold Assistant for Mouse/Media Shift; Capture takes F12 screenshots.',
        target: 'hybrid_xbox_kb_mouse',
        sourceHint: 'google_stadia',
        hidePhysicalDevice: true,
        passThroughRumble: true,
        layers: [
          ShiftLayerModel(
            index: 0,
            name: 'Main (Xbox 360)',
            colorHex: '#06B6D4',
            buttons: standardButtons,
            leftStick: const StickConfigModel(outputMode: 'left_stick'),
            rightStick: const StickConfigModel(outputMode: 'right_stick'),
            leftTrigger: const TriggerConfigModel(outputMode: 'left_trigger'),
            rightTrigger: const TriggerConfigModel(outputMode: 'right_trigger'),
          ),
          const ShiftLayerModel(
            index: 1,
            name: 'Desktop & Media Shift',
            colorHex: '#F59E0B',
            buttons: shift1Buttons,
            leftStick: StickConfigModel(outputMode: 'arrow_keys'),
            rightStick: StickConfigModel(outputMode: 'mouse', curve: 'precision', mouseSpeed: 18),
            leftTrigger: TriggerConfigModel(outputMode: 'mouse_right'),
            rightTrigger: TriggerConfigModel(outputMode: 'mouse_left'),
          ),
          const ShiftLayerModel(
            index: 2,
            name: 'Shift 2 (Custom)',
            colorHex: '#A855F7',
            buttons: {},
            leftStick: StickConfigModel(outputMode: 'left_stick'),
            rightStick: StickConfigModel(outputMode: 'right_stick'),
            leftTrigger: TriggerConfigModel(outputMode: 'left_trigger'),
            rightTrigger: TriggerConfigModel(outputMode: 'right_trigger'),
          ),
          const ShiftLayerModel(
            index: 3,
            name: 'Shift 3 (Custom)',
            colorHex: '#10B981',
            buttons: {},
            leftStick: StickConfigModel(outputMode: 'left_stick'),
            rightStick: StickConfigModel(outputMode: 'right_stick'),
            leftTrigger: TriggerConfigModel(outputMode: 'left_trigger'),
            rightTrigger: TriggerConfigModel(outputMode: 'right_trigger'),
          ),
        ],
      ),
    ];
  }
}
