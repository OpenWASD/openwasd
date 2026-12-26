// Strongly typed Dart models mirroring `openwasd-engine/src/model.rs` JSON IPC protocol.

class LogicalButton {
  static const south = 'south';
  static const east = 'east';
  static const west = 'west';
  static const north = 'north';
  static const leftBumper = 'left_bumper';
  static const rightBumper = 'right_bumper';
  static const leftTriggerBtn = 'left_trigger_btn';
  static const rightTriggerBtn = 'right_trigger_btn';
  static const back = 'back';
  static const start = 'start';
  static const guide = 'guide';
  static const leftStick = 'left_stick';
  static const rightStick = 'right_stick';
  static const dpadUp = 'dpad_up';
  static const dpadDown = 'dpad_down';
  static const dpadLeft = 'dpad_left';
  static const dpadRight = 'dpad_right';
  static const capture = 'capture';
  static const assistant = 'assistant';
  static const touchpad = 'touchpad';
  static const paddle1 = 'paddle1';
  static const paddle2 = 'paddle2';

  static const all = [
    south,
    east,
    west,
    north,
    leftBumper,
    rightBumper,
    leftTriggerBtn,
    rightTriggerBtn,
    back,
    start,
    guide,
    leftStick,
    rightStick,
    dpadUp,
    dpadDown,
    dpadLeft,
    dpadRight,
    capture,
    assistant,
    touchpad,
    paddle1,
    paddle2,
  ];

  static String label(String id, {String controllerKind = 'google_stadia'}) {
    final isPs = controllerKind == 'dual_shock4' || controllerKind == 'dual_sense';
    final isStadia = controllerKind == 'google_stadia';
    switch (id) {
      case south:
        return isPs ? 'Cross (✕)' : 'A';
      case east:
        return isPs ? 'Circle (○)' : 'B';
      case west:
        return isPs ? 'Square (□)' : 'X';
      case north:
        return isPs ? 'Triangle (△)' : 'Y';
      case leftBumper:
        return isPs || isStadia ? 'L1' : 'LB';
      case rightBumper:
        return isPs || isStadia ? 'R1' : 'RB';
      case leftTriggerBtn:
        return isPs || isStadia ? 'L2' : 'LT';
      case rightTriggerBtn:
        return isPs || isStadia ? 'R2' : 'RT';
      case back:
        return isStadia ? 'Options (⋯)' : (isPs ? 'Share' : 'View / Back');
      case start:
        return isStadia ? 'Menu (≡)' : (isPs ? 'Options' : 'Menu / Start');
      case guide:
        return isStadia ? 'Stadia' : (isPs ? 'PS' : 'Xbox Guide');
      case leftStick:
        return 'L3';
      case rightStick:
        return 'R3';
      case dpadUp:
        return 'D-Up';
      case dpadDown:
        return 'D-Down';
      case dpadLeft:
        return 'D-Left';
      case dpadRight:
        return 'D-Right';
      case capture:
        return 'Capture';
      case assistant:
        return isStadia ? 'Assistant' : 'Mute / Extra';
      case touchpad:
        return 'Touchpad';
      case paddle1:
        return 'Paddle L';
      case paddle2:
        return 'Paddle R';
      default:
        return id;
    }
  }
}

class KeyCodes {
  static const common = <String, String>{
    'space': 'Space',
    'enter': 'Enter',
    'escape': 'Escape',
    'tab': 'Tab',
    'left_shift': 'Left Shift',
    'left_ctrl': 'Left Ctrl',
    'left_alt': 'Left Alt',
    'super': 'Win / Super',
    'w': 'W',
    'a': 'A',
    's': 'S',
    'd': 'D',
    'e': 'E',
    'f': 'F',
    'q': 'Q',
    'r': 'R',
    'c': 'C',
    'v': 'V',
    'g': 'G',
    'm': 'M',
    'num1': '1',
    'num2': '2',
    'num3': '3',
    'num4': '4',
    'f12': 'F12 (Screenshot)',
    'print_screen': 'Print Screen',
    'arrow_up': 'Arrow Up',
    'arrow_down': 'Arrow Down',
    'arrow_left': 'Arrow Left',
    'arrow_right': 'Arrow Right',
    'volume_up': 'Volume Up',
    'volume_down': 'Volume Down',
    'volume_mute': 'Mute Audio',
    'media_play_pause': 'Play / Pause',
    'media_next': 'Next Track',
    'media_prev': 'Prev Track',
  };
}

class DeviceInfo {
  final String id;
  final String name;
  final int vendorId;
  final int productId;
  final String kind;
  final String connection;
  final bool connected;
  final bool isSimulated;
  final int? batteryPercent;

  const DeviceInfo({
    required this.id,
    required this.name,
    required this.vendorId,
    required this.productId,
    required this.kind,
    required this.connection,
    required this.connected,
    required this.isSimulated,
    this.batteryPercent,
  });

  factory DeviceInfo.fromJson(Map<String, dynamic> j) => DeviceInfo(
        id: j['id'] as String,
        name: j['name'] as String,
        vendorId: (j['vendor_id'] as num).toInt(),
        productId: (j['product_id'] as num).toInt(),
        kind: j['kind'] as String,
        connection: j['connection'] as String,
        connected: j['connected'] as bool? ?? true,
        isSimulated: j['is_simulated'] as bool? ?? false,
        batteryPercent: (j['battery_percent'] as num?)?.toInt(),
      );

  String get vidPidHex =>
      '${vendorId.toRadixString(16).padLeft(4, '0').toUpperCase()}:${productId.toRadixString(16).padLeft(4, '0').toUpperCase()}';
}

class ControllerInputState {
  final Set<String> buttons;
  final double leftStickX;
  final double leftStickY;
  final double rightStickX;
  final double rightStickY;
  final double leftTrigger;
  final double rightTrigger;

  const ControllerInputState({
    this.buttons = const {},
    this.leftStickX = 0,
    this.leftStickY = 0,
    this.rightStickX = 0,
    this.rightStickY = 0,
    this.leftTrigger = 0,
    this.rightTrigger = 0,
  });

  factory ControllerInputState.fromJson(Map<String, dynamic> j) => ControllerInputState(
        buttons: Set<String>.from((j['buttons'] as List? ?? []).map((e) => e.toString())),
        leftStickX: (j['left_stick_x'] as num? ?? 0).toDouble(),
        leftStickY: (j['left_stick_y'] as num? ?? 0).toDouble(),
        rightStickX: (j['right_stick_x'] as num? ?? 0).toDouble(),
        rightStickY: (j['right_stick_y'] as num? ?? 0).toDouble(),
        leftTrigger: (j['left_trigger'] as num? ?? 0).toDouble(),
        rightTrigger: (j['right_trigger'] as num? ?? 0).toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'buttons': buttons.toList(),
        'left_stick_x': leftStickX,
        'left_stick_y': leftStickY,
        'right_stick_x': rightStickX,
        'right_stick_y': rightStickY,
        'left_trigger': leftTrigger,
        'right_trigger': rightTrigger,
      };

  ControllerInputState copyWith({
    Set<String>? buttons,
    double? leftStickX,
    double? leftStickY,
    double? rightStickX,
    double? rightStickY,
    double? leftTrigger,
    double? rightTrigger,
  }) =>
      ControllerInputState(
        buttons: buttons ?? this.buttons,
        leftStickX: leftStickX ?? this.leftStickX,
        leftStickY: leftStickY ?? this.leftStickY,
        rightStickX: rightStickX ?? this.rightStickX,
        rightStickY: rightStickY ?? this.rightStickY,
        leftTrigger: leftTrigger ?? this.leftTrigger,
        rightTrigger: rightTrigger ?? this.rightTrigger,
      );
}

class VirtualOutputFrame {
  final int activeLayer;
  final Set<String> gamepadButtons;
  final double leftStickX;
  final double leftStickY;
  final double rightStickX;
  final double rightStickY;
  final double leftTrigger;
  final double rightTrigger;
  final Set<String> heldKeys;
  final Set<String> heldMouseButtons;
  final double mouseDeltaX;
  final double mouseDeltaY;
  final int mouseScrollY;

  const VirtualOutputFrame({
    this.activeLayer = 0,
    this.gamepadButtons = const {},
    this.leftStickX = 0,
    this.leftStickY = 0,
    this.rightStickX = 0,
    this.rightStickY = 0,
    this.leftTrigger = 0,
    this.rightTrigger = 0,
    this.heldKeys = const {},
    this.heldMouseButtons = const {},
    this.mouseDeltaX = 0,
    this.mouseDeltaY = 0,
    this.mouseScrollY = 0,
  });

  factory VirtualOutputFrame.fromJson(Map<String, dynamic> j) => VirtualOutputFrame(
        activeLayer: (j['active_layer'] as num? ?? 0).toInt(),
        gamepadButtons: Set<String>.from(
          (j['gamepad_buttons'] as List? ?? []).map((e) => e.toString()),
        ),
        leftStickX: (j['left_stick_x'] as num? ?? 0).toDouble(),
        leftStickY: (j['left_stick_y'] as num? ?? 0).toDouble(),
        rightStickX: (j['right_stick_x'] as num? ?? 0).toDouble(),
        rightStickY: (j['right_stick_y'] as num? ?? 0).toDouble(),
        leftTrigger: (j['left_trigger'] as num? ?? 0).toDouble(),
        rightTrigger: (j['right_trigger'] as num? ?? 0).toDouble(),
        heldKeys: Set<String>.from((j['held_keys'] as List? ?? []).map((e) => e.toString())),
        heldMouseButtons: Set<String>.from(
          (j['held_mouse_buttons'] as List? ?? []).map((e) => e.toString()),
        ),
        mouseDeltaX: (j['mouse_delta_x'] as num? ?? 0).toDouble(),
        mouseDeltaY: (j['mouse_delta_y'] as num? ?? 0).toDouble(),
        mouseScrollY: (j['mouse_scroll_y'] as num? ?? 0).toInt(),
      );
}

class OutputActionModel {
  final String type;
  final String? button;
  final String? key;
  final List<String>? keys;
  final int? layer;
  final bool? toggle;
  final int? deltaY;
  final List<Map<String, dynamic>>? steps;

  const OutputActionModel({
    required this.type,
    this.button,
    this.key,
    this.keys,
    this.layer,
    this.toggle,
    this.deltaY,
    this.steps,
  });

  factory OutputActionModel.fromJson(Map<String, dynamic> j) => OutputActionModel(
        type: j['type'] as String? ?? 'disabled',
        button: j['button'] as String?,
        key: j['key'] as String?,
        keys: (j['keys'] as List?)?.map((e) => e.toString()).toList(),
        layer: (j['layer'] as num?)?.toInt(),
        toggle: j['toggle'] as bool?,
        deltaY: (j['delta_y'] as num?)?.toInt(),
        steps: (j['steps'] as List?)?.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      );

  Map<String, dynamic> toJson() {
    switch (type) {
      case 'gamepad_button':
        return {'type': 'gamepad_button', 'button': button ?? LogicalButton.south};
      case 'key':
        return {'type': 'key', 'key': key ?? 'space'};
      case 'key_chord':
        return {'type': 'key_chord', 'keys': keys ?? ['left_alt', 'tab']};
      case 'mouse_button':
        return {'type': 'mouse_button', 'button': button ?? 'left'};
      case 'mouse_scroll':
        return {'type': 'mouse_scroll', 'delta_y': deltaY ?? 1};
      case 'shift_layer':
        return {'type': 'shift_layer', 'layer': layer ?? 1, 'toggle': toggle ?? false};
      case 'macro':
        return {'type': 'macro', 'steps': steps ?? []};
      default:
        return {'type': 'disabled'};
    }
  }

  String shortBadge() {
    switch (type) {
      case 'gamepad_button':
        return 'XB ${LogicalButton.label(button ?? 'south', controllerKind: 'xbox')}';
      case 'key':
        return KeyCodes.common[key] ?? (key ?? '').toUpperCase();
      case 'key_chord':
        return (keys ?? []).map((k) => KeyCodes.common[k] ?? k.toUpperCase()).join('+');
      case 'mouse_button':
        return 'Mouse ${(button ?? 'left').toUpperCase()}';
      case 'mouse_scroll':
        return (deltaY ?? 1) > 0 ? 'Scroll Up' : 'Scroll Dn';
      case 'shift_layer':
        return '${(toggle ?? false) ? 'Toggle' : 'Hold'} S${layer ?? 1}';
      case 'macro':
        return 'Macro (${steps?.length ?? 0})';
      default:
        return 'Unmapped';
    }
  }
}

class ActivatorModeModel {
  final String mode; // normal | turbo | toggle
  final int intervalMs;

  const ActivatorModeModel({this.mode = 'normal', this.intervalMs = 50});

  factory ActivatorModeModel.fromJson(Map<String, dynamic> j) => ActivatorModeModel(
        mode: j['mode'] as String? ?? 'normal',
        intervalMs: (j['interval_ms'] as num? ?? 50).toInt(),
      );

  Map<String, dynamic> toJson() {
    if (mode == 'turbo') {
      return {'mode': 'turbo', 'interval_ms': intervalMs};
    }
    return {'mode': mode};
  }
}

class ButtonBindingModel {
  final List<OutputActionModel> actions;
  final ActivatorModeModel activator;
  final String? label;

  const ButtonBindingModel({
    required this.actions,
    this.activator = const ActivatorModeModel(),
    this.label,
  });

  factory ButtonBindingModel.fromJson(Map<String, dynamic> j) => ButtonBindingModel(
        actions: (j['actions'] as List? ?? [])
            .map((e) => OutputActionModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        activator: j['activator'] != null
            ? ActivatorModeModel.fromJson(Map<String, dynamic>.from(j['activator'] as Map))
            : const ActivatorModeModel(),
        label: j['label'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'actions': actions.map((a) => a.toJson()).toList(),
        'activator': activator.toJson(),
        if (label != null) 'label': label,
      };

  String summary() {
    if (actions.isEmpty) return 'Unmapped';
    final base = actions.first.shortBadge();
    if (activator.mode == 'turbo') return '$base ⚡';
    if (activator.mode == 'toggle') return '$base ⟳';
    return base;
  }
}

class StickConfigModel {
  final String outputMode;
  final double innerDeadzone;
  final double outerDeadzone;
  final String curve;
  final double sensitivity;
  final bool invertX;
  final bool invertY;
  final double mouseSpeed;
  final double digitalThreshold;

  const StickConfigModel({
    required this.outputMode,
    this.innerDeadzone = 0.08,
    this.outerDeadzone = 0.98,
    this.curve = 'linear',
    this.sensitivity = 1.0,
    this.invertX = false,
    this.invertY = false,
    this.mouseSpeed = 16.0,
    this.digitalThreshold = 0.35,
  });

  factory StickConfigModel.fromJson(Map<String, dynamic> j) => StickConfigModel(
        outputMode: j['output_mode'] as String? ?? 'left_stick',
        innerDeadzone: (j['inner_deadzone'] as num? ?? 0.08).toDouble(),
        outerDeadzone: (j['outer_deadzone'] as num? ?? 0.98).toDouble(),
        curve: j['curve'] as String? ?? 'linear',
        sensitivity: (j['sensitivity'] as num? ?? 1.0).toDouble(),
        invertX: j['invert_x'] as bool? ?? false,
        invertY: j['invert_y'] as bool? ?? false,
        mouseSpeed: (j['mouse_speed'] as num? ?? 16.0).toDouble(),
        digitalThreshold: (j['digital_threshold'] as num? ?? 0.35).toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'output_mode': outputMode,
        'inner_deadzone': innerDeadzone,
        'outer_deadzone': outerDeadzone,
        'curve': curve,
        'sensitivity': sensitivity,
        'invert_x': invertX,
        'invert_y': invertY,
        'mouse_speed': mouseSpeed,
        'digital_threshold': digitalThreshold,
      };

  StickConfigModel copyWith({
    String? outputMode,
    double? innerDeadzone,
    double? outerDeadzone,
    String? curve,
    double? sensitivity,
    bool? invertX,
    bool? invertY,
    double? mouseSpeed,
    double? digitalThreshold,
  }) =>
      StickConfigModel(
        outputMode: outputMode ?? this.outputMode,
        innerDeadzone: innerDeadzone ?? this.innerDeadzone,
        outerDeadzone: outerDeadzone ?? this.outerDeadzone,
        curve: curve ?? this.curve,
        sensitivity: sensitivity ?? this.sensitivity,
        invertX: invertX ?? this.invertX,
        invertY: invertY ?? this.invertY,
        mouseSpeed: mouseSpeed ?? this.mouseSpeed,
        digitalThreshold: digitalThreshold ?? this.digitalThreshold,
      );
}

class TriggerConfigModel {
  final String outputMode;
  final double deadzone;
  final double fullPullThreshold;
  final bool hairTrigger;

  const TriggerConfigModel({
    required this.outputMode,
    this.deadzone = 0.04,
    this.fullPullThreshold = 0.95,
    this.hairTrigger = false,
  });

  factory TriggerConfigModel.fromJson(Map<String, dynamic> j) => TriggerConfigModel(
        outputMode: j['output_mode'] as String? ?? 'left_trigger',
        deadzone: (j['deadzone'] as num? ?? 0.04).toDouble(),
        fullPullThreshold: (j['full_pull_threshold'] as num? ?? 0.95).toDouble(),
        hairTrigger: j['hair_trigger'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'output_mode': outputMode,
        'deadzone': deadzone,
        'full_pull_threshold': fullPullThreshold,
        'hair_trigger': hairTrigger,
      };

  TriggerConfigModel copyWith({
    String? outputMode,
    double? deadzone,
    double? fullPullThreshold,
    bool? hairTrigger,
  }) =>
      TriggerConfigModel(
        outputMode: outputMode ?? this.outputMode,
        deadzone: deadzone ?? this.deadzone,
        fullPullThreshold: fullPullThreshold ?? this.fullPullThreshold,
        hairTrigger: hairTrigger ?? this.hairTrigger,
      );
}

class ShiftLayerModel {
  final int index;
  final String name;
  final String colorHex;
  final Map<String, ButtonBindingModel> buttons;
  final StickConfigModel leftStick;
  final StickConfigModel rightStick;
  final TriggerConfigModel leftTrigger;
  final TriggerConfigModel rightTrigger;

  const ShiftLayerModel({
    required this.index,
    required this.name,
    required this.colorHex,
    required this.buttons,
    required this.leftStick,
    required this.rightStick,
    required this.leftTrigger,
    required this.rightTrigger,
  });

  factory ShiftLayerModel.fromJson(Map<String, dynamic> j) {
    final rawButtons = Map<String, dynamic>.from(j['buttons'] as Map? ?? {});
    return ShiftLayerModel(
      index: (j['index'] as num? ?? 0).toInt(),
      name: j['name'] as String? ?? 'Layer',
      colorHex: j['color_hex'] as String? ?? '#06B6D4',
      buttons: rawButtons.map(
        (k, v) => MapEntry(k, ButtonBindingModel.fromJson(Map<String, dynamic>.from(v as Map))),
      ),
      leftStick: StickConfigModel.fromJson(Map<String, dynamic>.from(j['left_stick'] as Map)),
      rightStick: StickConfigModel.fromJson(Map<String, dynamic>.from(j['right_stick'] as Map)),
      leftTrigger:
          TriggerConfigModel.fromJson(Map<String, dynamic>.from(j['left_trigger'] as Map)),
      rightTrigger:
          TriggerConfigModel.fromJson(Map<String, dynamic>.from(j['right_trigger'] as Map)),
    );
  }

  Map<String, dynamic> toJson() => {
        'index': index,
        'name': name,
        'color_hex': colorHex,
        'buttons': buttons.map((k, v) => MapEntry(k, v.toJson())),
        'left_stick': leftStick.toJson(),
        'right_stick': rightStick.toJson(),
        'left_trigger': leftTrigger.toJson(),
        'right_trigger': rightTrigger.toJson(),
      };

  ShiftLayerModel copyWith({
    String? name,
    Map<String, ButtonBindingModel>? buttons,
    StickConfigModel? leftStick,
    StickConfigModel? rightStick,
    TriggerConfigModel? leftTrigger,
    TriggerConfigModel? rightTrigger,
  }) =>
      ShiftLayerModel(
        index: index,
        name: name ?? this.name,
        colorHex: colorHex,
        buttons: buttons ?? this.buttons,
        leftStick: leftStick ?? this.leftStick,
        rightStick: rightStick ?? this.rightStick,
        leftTrigger: leftTrigger ?? this.leftTrigger,
        rightTrigger: rightTrigger ?? this.rightTrigger,
      );
}

class RemapProfileModel {
  final String id;
  final String name;
  final String description;
  final String target;
  final String? sourceHint;
  final bool hidePhysicalDevice;
  final bool passThroughRumble;
  final List<ShiftLayerModel> layers;

  const RemapProfileModel({
    required this.id,
    required this.name,
    required this.description,
    required this.target,
    this.sourceHint,
    required this.hidePhysicalDevice,
    required this.passThroughRumble,
    required this.layers,
  });

  factory RemapProfileModel.fromJson(Map<String, dynamic> j) => RemapProfileModel(
        id: j['id'] as String,
        name: j['name'] as String,
        description: j['description'] as String? ?? '',
        target: j['target'] as String? ?? 'hybrid_xbox_kb_mouse',
        sourceHint: j['source_hint'] as String?,
        hidePhysicalDevice: j['hide_physical_device'] as bool? ?? true,
        passThroughRumble: j['pass_through_rumble'] as bool? ?? true,
        layers: (j['layers'] as List? ?? [])
            .map((e) => ShiftLayerModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'target': target,
        if (sourceHint != null) 'source_hint': sourceHint,
        'hide_physical_device': hidePhysicalDevice,
        'pass_through_rumble': passThroughRumble,
        'layers': layers.map((l) => l.toJson()).toList(),
      };

  ShiftLayerModel layerAt(int idx) =>
      layers.firstWhere((l) => l.index == idx, orElse: () => layers.first);

  RemapProfileModel copyWith({
    String? id,
    String? name,
    String? description,
    String? target,
    bool? hidePhysicalDevice,
    bool? passThroughRumble,
    List<ShiftLayerModel>? layers,
  }) =>
      RemapProfileModel(
        id: id ?? this.id,
        name: name ?? this.name,
        description: description ?? this.description,
        target: target ?? this.target,
        sourceHint: sourceHint,
        hidePhysicalDevice: hidePhysicalDevice ?? this.hidePhysicalDevice,
        passThroughRumble: passThroughRumble ?? this.passThroughRumble,
        layers: layers ?? this.layers,
      );

  static String targetLabel(String target) {
    switch (target) {
      case 'xbox360':
        return 'Virtual Xbox 360';
      case 'dual_shock4':
        return 'Virtual DualShock 4';
      case 'keyboard_mouse':
        return 'Keyboard & Mouse';
      case 'hybrid_xbox_kb_mouse':
        return 'Xbox 360 + KB/Mouse';
      default:
        return target;
    }
  }
}

class SystemHealthModel {
  final String os;
  final bool virtualGamepadAvailable;
  final String virtualGamepadDriver;
  final bool deviceHidingAvailable;
  final String deviceHidingDriver;
  final bool keyboardMouseAvailable;
  final List<String> warnings;
  final List<String> setupSteps;

  const SystemHealthModel({
    required this.os,
    required this.virtualGamepadAvailable,
    required this.virtualGamepadDriver,
    required this.deviceHidingAvailable,
    required this.deviceHidingDriver,
    required this.keyboardMouseAvailable,
    required this.warnings,
    required this.setupSteps,
  });

  factory SystemHealthModel.fromJson(Map<String, dynamic> j) => SystemHealthModel(
        os: j['os'] as String? ?? 'unknown',
        virtualGamepadAvailable: j['virtual_gamepad_available'] as bool? ?? false,
        virtualGamepadDriver: j['virtual_gamepad_driver'] as String? ?? 'Unknown',
        deviceHidingAvailable: j['device_hiding_available'] as bool? ?? false,
        deviceHidingDriver: j['device_hiding_driver'] as String? ?? 'Unknown',
        keyboardMouseAvailable: j['keyboard_mouse_available'] as bool? ?? false,
        warnings: (j['warnings'] as List? ?? []).map((e) => e.toString()).toList(),
        setupSteps: (j['setup_steps'] as List? ?? []).map((e) => e.toString()).toList(),
      );
}
