// Lean Dart models matching the active JSON messages from `openwasd-engine`.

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
        return isStadia ? 'Options (⋯)' : (isPs ? 'Share' : 'View');
      case start:
        return isStadia ? 'Menu (≡)' : (isPs ? 'Options' : 'Menu');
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
        return isStadia ? 'Assistant' : 'Mute';
      case touchpad:
        return 'Touchpad';
      default:
        return id;
    }
  }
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

  const DeviceInfo({
    required this.id,
    required this.name,
    required this.vendorId,
    required this.productId,
    required this.kind,
    required this.connection,
    required this.connected,
    required this.isSimulated,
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

  ControllerInputState copyWith({Set<String>? buttons}) => ControllerInputState(
        buttons: buttons ?? this.buttons,
        leftStickX: leftStickX,
        leftStickY: leftStickY,
        rightStickX: rightStickX,
        rightStickY: rightStickY,
        leftTrigger: leftTrigger,
        rightTrigger: rightTrigger,
      );
}

class VirtualOutputFrame {
  final Set<String> gamepadButtons;
  final double leftStickX;
  final double leftStickY;
  final double rightStickX;
  final double rightStickY;
  final double leftTrigger;
  final double rightTrigger;
  final Set<String> heldKeys;
  final Set<String> heldMouseButtons;

  const VirtualOutputFrame({
    this.gamepadButtons = const {},
    this.leftStickX = 0,
    this.leftStickY = 0,
    this.rightStickX = 0,
    this.rightStickY = 0,
    this.leftTrigger = 0,
    this.rightTrigger = 0,
    this.heldKeys = const {},
    this.heldMouseButtons = const {},
  });

  factory VirtualOutputFrame.fromJson(Map<String, dynamic> j) => VirtualOutputFrame(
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
      );
}

class RemapProfileModel {
  final String id;
  final String name;
  final String description;
  final String target;

  const RemapProfileModel({
    required this.id,
    required this.name,
    required this.description,
    required this.target,
  });

  factory RemapProfileModel.fromJson(Map<String, dynamic> j) => RemapProfileModel(
        id: j['id'] as String,
        name: j['name'] as String,
        description: j['description'] as String? ?? '',
        target: j['target'] as String? ?? 'xbox360',
      );

  static String targetLabel(String target) {
    switch (target) {
      case 'xbox360':
        return 'Virtual Xbox 360';
      case 'dual_shock4':
        return 'Virtual DualShock 4';
      case 'keyboard_mouse':
        return 'Keyboard & Mouse';
      default:
        return target;
    }
  }
}

class SystemHealthModel {
  final String os;
  final bool virtualGamepadAvailable;
  final String virtualGamepadDriver;
  final List<String> setupSteps;

  const SystemHealthModel({
    required this.os,
    required this.virtualGamepadAvailable,
    required this.virtualGamepadDriver,
    required this.setupSteps,
  });

  factory SystemHealthModel.fromJson(Map<String, dynamic> j) => SystemHealthModel(
        os: j['os'] as String? ?? 'unknown',
        virtualGamepadAvailable: j['virtual_gamepad_available'] as bool? ?? false,
        virtualGamepadDriver: j['virtual_gamepad_driver'] as String? ?? 'Unknown',
        setupSteps: (j['setup_steps'] as List? ?? []).map((e) => e.toString()).toList(),
      );
}
