import 'package:flutter/material.dart';

import '../models/openwasd_models.dart';
import '../services/engine_client.dart';
import '../services/window_controls.dart';
import '../theme/app_theme.dart';
import '../widgets/controller_outline.dart';

/// Seamless frameless controller converter layout (fits 884x780 with no scrollbar):
/// - Seamless draggable header with app icon, status, Global Stop, Dark/Light slider, Minimize & Close
/// - Horizontal conversion row: [Detected Input Device (auto-dropdown on 2+)] -> [Xbox 360] [DualShock] [Switch] [More v]
///   (target boxes are greyed out & unclickable when no input device is connected)
/// - Center connected controller outline with live button & stick highlights
/// - Bottom Live Input & Output Monitor + compact driver status bar
class HomeShell extends StatefulWidget {
  final EngineClient client;
  final bool isLightMode;
  final ValueChanged<bool> onThemeChanged;

  const HomeShell({
    super.key,
    required this.client,
    required this.isLightMode,
    required this.onThemeChanged,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  bool _useVirtualTestPad = false;

  static const _primaryProfileIds = {
    'preset-xbox360',
    'preset-universal-ds4',
    'preset-switch',
  };

  @override
  Widget build(BuildContext context) {
    final colors = AppPalette.of(context);

    return AnimatedBuilder(
      animation: widget.client,
      builder: (context, _) {
        final client = widget.client;
        final physical = client.physicalDevices;
        final activeDevice = _resolveVisibleDevice(client, physical);

        return Scaffold(
          body: Container(
            decoration: BoxDecoration(
              color: colors.bg,
              border: Border.all(color: colors.border.withValues(alpha: 0.85)),
            ),
            child: Center(
              child: ConstrainedBox(
                // Exact width of the square-box row (176 + 40 + 136*3 + 140 + 14*5 = 834)
                constraints: const BoxConstraints(maxWidth: 834),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 10, 0, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _seamlessHeader(client, colors),
                      if (client.lastError != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: colors.amber.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: colors.amber.withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.info_outline, size: 14, color: colors.amber),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  client.lastError!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: colors.amber, fontSize: 11),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      _conversionBoxRow(client, physical, activeDevice, colors),
                      const SizedBox(height: 14),
                      Expanded(
                        child: ControllerOutlineView(
                          device: activeDevice,
                          input: (client.remapEnabled ||
                                  (_useVirtualTestPad && (activeDevice?.isSimulated ?? false)))
                              ? client.inputState
                              : const ControllerInputState(),
                          isConverting: client.remapEnabled && activeDevice != null,
                          interactiveTestMode:
                              _useVirtualTestPad && (activeDevice?.isSimulated ?? false),
                          onToggleTestButton: (btn) {
                            final cur = client.inputState;
                            final next = Set<String>.from(cur.buttons);
                            if (!next.remove(btn)) next.add(btn);
                            client.updateSimulatedInput(cur.copyWith(buttons: next));
                          },
                        ),
                      ),
                      const SizedBox(height: 14),
                      _liveInputMonitorCard(client, activeDevice, colors),
                      const SizedBox(height: 10),
                      _driverHealthBar(client.health, colors),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  DeviceInfo? _resolveVisibleDevice(EngineClient client, List<DeviceInfo> physical) {
    if (_useVirtualTestPad) {
      return client.simulatedDevice;
    }
    if (physical.isEmpty) return null;
    for (final d in physical) {
      if (d.id == client.selectedDeviceId) return d;
    }
    return physical.first;
  }

  /// Seamless top header integrated directly into the app canvas (no distinct OS toolbar).
  /// Dragging the title/empty area moves the frameless window; header buttons stay outside
  /// the drag detector so clicks on Stop / Theme Slider / Minimize / Close are never hijacked.
  Widget _seamlessHeader(EngineClient client, AppPalette colors) {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) => WindowControls.startDrag(),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: Image.asset(
                      'assets/brand/openwasd_icon.png',
                      width: 34,
                      height: 34,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'OpenWASD',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            height: 1.1,
                            color: colors.textPrimary,
                          ),
                        ),
                        Text(
                          'Controller Converter',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: colors.textMuted, fontSize: 10.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Global Stop button (always visible, highlighted when converting is active)
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: client.remapEnabled ? colors.coral : colors.surface,
              foregroundColor: client.remapEnabled ? Colors.white : colors.textMuted,
              disabledBackgroundColor: colors.surface,
              disabledForegroundColor: colors.textMuted,
              side: BorderSide(
                color: client.remapEnabled ? colors.coral : colors.border,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              minimumSize: const Size(0, 32),
            ),
            onPressed: client.remapEnabled ? () => client.setRemapEnabled(false) : null,
            icon: const Icon(Icons.stop_circle_outlined, size: 15),
            label: Text(
              client.remapEnabled ? 'Stop Converting' : 'Stopped',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11),
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: (client.connected ? colors.active : colors.amber).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: (client.connected ? colors.active : colors.amber).withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: client.connected ? colors.active : colors.amber,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  client.connected ? 'Engine Connected' : 'Local Preview',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: client.connected ? colors.active : colors.amber,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _themeToggleSlider(colors),
          const SizedBox(width: 8),
          Container(width: 1, height: 18, color: colors.border),
          const SizedBox(width: 4),
          _windowControlButton(
            key: const ValueKey('window_minimize_btn'),
            icon: Icons.remove_rounded,
            tooltip: 'Minimize',
            colors: colors,
            onTap: WindowControls.minimize,
          ),
          const SizedBox(width: 2),
          _windowControlButton(
            key: const ValueKey('window_close_btn'),
            icon: Icons.close_rounded,
            tooltip: 'Close',
            colors: colors,
            isClose: true,
            onTap: () {
              client.shutdownEngine();
              WindowControls.close();
            },
          ),
        ],
      ),
    );
  }

  /// Compact Dark / Light mode pill slider (Dark on left, website-matched Light on right).
  Widget _themeToggleSlider(AppPalette colors) {
    final isLight = widget.isLightMode;

    return Tooltip(
      message: isLight ? 'Switch to Dark Mode' : 'Switch to Light Mode',
      child: Semantics(
        button: true,
        toggled: isLight,
        label: 'Toggle Dark and Light Mode',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            key: const ValueKey('theme_mode_slider'),
            onTap: () => widget.onThemeChanged(!isLight),
            onHorizontalDragEnd: (details) {
              final vx = details.primaryVelocity ?? 0;
              if (vx > 40 && !isLight) {
                widget.onThemeChanged(true);
              } else if (vx < -40 && isLight) {
                widget.onThemeChanged(false);
              }
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              width: 56,
              height: 28,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isLight ? colors.accent.withValues(alpha: 0.45) : colors.border,
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Icon(
                          Icons.dark_mode_rounded,
                          size: 12,
                          color: isLight ? colors.textMuted : Colors.transparent,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Icon(
                          Icons.light_mode_rounded,
                          size: 12,
                          color: isLight ? Colors.transparent : colors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  AnimatedAlign(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    alignment: isLight ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: colors.accent,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isLight ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                        size: 12,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _windowControlButton({
    required Key key,
    required IconData icon,
    required String tooltip,
    required AppPalette colors,
    required VoidCallback onTap,
    bool isClose = false,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: key,
          onTap: onTap,
          hoverColor: isClose
              ? colors.coral.withValues(alpha: 0.85)
              : colors.surfaceElevated,
          child: SizedBox(
            width: 32,
            height: 30,
            child: Icon(
              icon,
              size: 16,
              color: colors.textMuted,
            ),
          ),
        ),
      ),
    );
  }

  /// Horizontal row of compact square boxes matching the user's mockup:
  /// [Detected Input Device]  --->  [Xbox 360] [DualShock] [Switch] [More Controllers v]
  Widget _conversionBoxRow(
    EngineClient client,
    List<DeviceInfo> physical,
    DeviceInfo? activeDevice,
    AppPalette colors,
  ) {
    final hasDevice = activeDevice != null;
    final extraProfiles =
        client.profiles.where((p) => !_primaryProfileIds.contains(p.id)).toList();
    final isExtraActive =
        hasDevice && client.remapEnabled && !_primaryProfileIds.contains(client.activeProfile.id);

    return Wrap(
      spacing: 14,
      runSpacing: 14,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.center,
      children: [
        _detectedInputSquare(client, physical, activeDevice, colors),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Icon(
            Icons.arrow_forward_rounded,
            size: 32,
            color: (hasDevice && client.remapEnabled)
                ? colors.active
                : colors.textMuted.withValues(alpha: hasDevice ? 1.0 : 0.4),
          ),
        ),
        _targetProfileSquare(
          client: client,
          profileId: 'preset-xbox360',
          title: 'Xbox 360\nController',
          icon: Icons.sports_esports,
          enabled: hasDevice,
          colors: colors,
        ),
        _targetProfileSquare(
          client: client,
          profileId: 'preset-universal-ds4',
          title: 'DualShock\nController',
          icon: Icons.gamepad_outlined,
          enabled: hasDevice,
          colors: colors,
        ),
        _targetProfileSquare(
          client: client,
          profileId: 'preset-switch',
          title: 'Switch\nController',
          icon: Icons.videogame_asset_outlined,
          enabled: hasDevice,
          colors: colors,
        ),
        _moreControllersSquare(client, extraProfiles, isExtraActive, hasDevice, colors),
      ],
    );
  }

  Widget _detectedInputSquare(
    EngineClient client,
    List<DeviceInfo> physical,
    DeviceInfo? activeDevice,
    AppPalette colors,
  ) {
    final multiPhysical = !_useVirtualTestPad && physical.length >= 2;
    final hasDevice = activeDevice != null;
    final isBt = activeDevice?.connection == 'bluetooth';
    final isSim = activeDevice?.isSimulated ?? false;
    final accent = !hasDevice
        ? colors.textMuted
        : isSim
            ? colors.amber
            : isBt
                ? colors.accent
                : colors.active;

    return Container(
      width: 176,
      height: 118,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: hasDevice ? accent.withValues(alpha: 0.7) : colors.border,
          width: hasDevice ? 1.6 : 1.2,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                !hasDevice
                    ? Icons.bluetooth_searching
                    : isSim
                        ? Icons.science
                        : isBt
                            ? Icons.bluetooth_connected
                            : Icons.usb,
                size: 16,
                color: accent,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  !hasDevice
                      ? 'NO INPUT'
                      : multiPhysical
                          ? '${physical.length} DETECTED'
                          : isSim
                              ? 'TEST PAD'
                              : isBt
                                  ? 'BLUETOOTH'
                                  : 'USB CABLE',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (multiPhysical)
            DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                key: const ValueKey('multi_device_dropdown'),
                isExpanded: true,
                isDense: true,
                value: activeDevice!.id,
                dropdownColor: colors.surface,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
                items: physical
                    .map(
                      (d) => DropdownMenuItem(
                        value: d.id,
                        child: Text(d.name, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (id) {
                  if (id != null) client.selectDevice(id);
                },
              ),
            )
          else
            Text(
              activeDevice?.name ?? 'Detected Input\nDevice Here',
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: hasDevice ? colors.textPrimary : colors.textMuted,
              ),
            ),
          if (hasDevice && !multiPhysical) ...[
            const SizedBox(height: 4),
            Text(
              activeDevice.vidPidHex,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 10,
                color: colors.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _targetProfileSquare({
    required EngineClient client,
    required String profileId,
    required String title,
    required IconData icon,
    required bool enabled,
    required AppPalette colors,
  }) {
    final isActive = enabled && client.remapEnabled && client.activeProfile.id == profileId;
    final isSelected = enabled && client.activeProfile.id == profileId;

    return SizedBox(
      width: 136,
      height: 118,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.45,
        child: Material(
          color: !enabled
              ? colors.surface.withValues(alpha: 0.72)
              : isActive
                  ? colors.active.withValues(alpha: widget.isLightMode ? 0.12 : 0.16)
                  : isSelected
                      ? colors.surfaceElevated
                      : colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: !enabled
                  ? colors.border.withValues(alpha: 0.75)
                  : isActive
                      ? colors.active
                      : isSelected
                          ? colors.accent.withValues(alpha: 0.65)
                          : colors.border,
              width: isActive ? 2.0 : 1.2,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? () => client.convertToProfile(profileId) : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 24,
                    color: isActive ? colors.active : colors.textMuted,
                  ),
                  const SizedBox(height: 7),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                      color: enabled ? colors.textPrimary : colors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    !enabled
                        ? 'Connect input'
                        : isActive
                            ? 'ACTIVE'
                            : 'Click to convert',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
                      color: isActive ? colors.active : colors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _moreControllersSquare(
    EngineClient client,
    List<RemapProfileModel> extraProfiles,
    bool isExtraActive,
    bool hasDevice,
    AppPalette colors,
  ) {
    return SizedBox(
      width: 140,
      height: 118,
      child: Opacity(
        opacity: hasDevice ? 1.0 : 0.68,
        child: Material(
          color: isExtraActive
              ? colors.active.withValues(alpha: widget.isLightMode ? 0.12 : 0.16)
              : colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: isExtraActive ? colors.active : colors.border,
              width: isExtraActive ? 2.0 : 1.2,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: PopupMenuButton<String>(
            tooltip: 'More controller targets & test pad',
            color: colors.surface,
            onSelected: (value) {
              if (value == '__toggle_test_pad__') {
                setState(() => _useVirtualTestPad = !_useVirtualTestPad);
                final sim = client.simulatedDevice;
                if (_useVirtualTestPad && sim != null) {
                  client.selectDevice(sim.id);
                } else if (client.physicalDevices.isNotEmpty) {
                  client.selectDevice(client.physicalDevices.first.id);
                }
              } else if (hasDevice) {
                client.convertToProfile(value);
              }
            },
            itemBuilder: (context) => [
              for (final p in extraProfiles)
                PopupMenuItem<String>(
                  value: p.id,
                  enabled: hasDevice,
                  child: Row(
                    children: [
                      Icon(
                        p.target == 'keyboard_mouse' ? Icons.keyboard : Icons.gamepad,
                        size: 16,
                        color: hasDevice ? colors.accent : colors.textMuted,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        p.name,
                        style: TextStyle(
                          fontSize: 13,
                          color: hasDevice ? colors.textPrimary : colors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              if (extraProfiles.isNotEmpty) const PopupMenuDivider(),
              PopupMenuItem<String>(
                value: '__toggle_test_pad__',
                child: Row(
                  children: [
                    Icon(
                      _useVirtualTestPad ? Icons.visibility_off_outlined : Icons.science_outlined,
                      size: 16,
                      color: colors.amber,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _useVirtualTestPad ? 'Disable Virtual Test Pad' : 'Use Virtual Test Pad',
                      style: TextStyle(fontSize: 13, color: colors.textPrimary),
                    ),
                  ],
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.tune_rounded,
                    size: 24,
                    color: isExtraActive ? colors.active : colors.textMuted,
                  ),
                  const SizedBox(height: 7),
                  Text(
                    isExtraActive ? client.activeProfile.name : 'More\nControllers',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Icon(Icons.keyboard_arrow_down, size: 16, color: colors.textMuted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _liveInputMonitorCard(
    EngineClient client,
    DeviceInfo? activeDevice,
    AppPalette colors,
  ) {
    final showLive =
        client.remapEnabled || (_useVirtualTestPad && (activeDevice?.isSimulated ?? false));
    final inp = showLive ? client.inputState : const ControllerInputState();
    final out = client.remapEnabled ? client.outputFrame : const VirtualOutputFrame();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.sensors, size: 17, color: colors.accent),
                const SizedBox(width: 8),
                Text(
                  'Live Input & Output Monitor',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: colors.textPrimary,
                  ),
                ),
                const Spacer(),
                Text(
                  activeDevice?.name ?? 'No Controller',
                  style: TextStyle(color: colors.textMuted, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 640;
                final inputBox = _ioPanel(
                  title: showLive ? 'DETECTED INPUT' : 'DETECTED INPUT (STOPPED)',
                  accent: showLive ? colors.accent : colors.textMuted,
                  colors: colors,
                  lx: inp.leftStickX,
                  ly: inp.leftStickY,
                  rx: inp.rightStickX,
                  ry: inp.rightStickY,
                  lt: inp.leftTrigger,
                  rt: inp.rightTrigger,
                  emptyHint: showLive
                      ? 'Press any button on your controller to test...'
                      : 'Stopped — select a target above to start.',
                  badges: inp.buttons
                      .map((b) => LogicalButton.label(
                            b,
                            controllerKind: activeDevice?.kind ?? 'google_stadia',
                          ))
                      .toList(),
                );
                final outputBox = _ioPanel(
                  title: client.remapEnabled
                      ? 'VIRTUAL OUTPUT (${client.activeProfile.name.toUpperCase()})'
                      : 'VIRTUAL OUTPUT (STOPPED)',
                  accent: client.remapEnabled ? colors.active : colors.textMuted,
                  colors: colors,
                  lx: out.leftStickX,
                  ly: out.leftStickY,
                  rx: out.rightStickX,
                  ry: out.rightStickY,
                  lt: out.leftTrigger,
                  rt: out.rightTrigger,
                  emptyHint: client.remapEnabled
                      ? 'Press any button on your controller to test...'
                      : 'Virtual controller stopped.',
                  badges: [
                    ...out.gamepadButtons
                        .map((b) => LogicalButton.label(b, controllerKind: 'xbox')),
                    ...out.heldKeys.map((k) => 'Key:${k.toUpperCase()}'),
                    ...out.heldMouseButtons.map((m) => 'Mouse:${m.toUpperCase()}'),
                  ],
                );
                if (wide) {
                  return Row(
                    children: [
                      Expanded(child: inputBox),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Icon(Icons.arrow_forward_rounded, color: colors.textMuted),
                      ),
                      Expanded(child: outputBox),
                    ],
                  );
                }
                return Column(
                  children: [
                    inputBox,
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Icon(Icons.arrow_downward_rounded, color: colors.textMuted),
                    ),
                    outputBox,
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _ioPanel({
    required String title,
    required Color accent,
    required AppPalette colors,
    required double lx,
    required double ly,
    required double rx,
    required double ry,
    required double lt,
    required double rt,
    required String emptyHint,
    required List<String> badges,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: accent,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _miniStick('LS', lx, ly, accent, colors),
              const SizedBox(width: 10),
              _miniStick('RS', rx, ry, accent, colors),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: [
                    _miniTrigger('LT', lt, accent, colors),
                    const SizedBox(height: 6),
                    _miniTrigger('RT', rt, accent, colors),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Fixed-height badge strip so pressed button chips never change card height
          // or cause the controller outline above to jump vertically.
          SizedBox(
            height: 28,
            child: Align(
              alignment: Alignment.centerLeft,
              child: badges.isEmpty
                  ? Text(
                      emptyHint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: colors.textMuted, fontSize: 11),
                    )
                  : SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (var i = 0; i < badges.length; i++) ...[
                            if (i > 0) const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: accent.withValues(alpha: 0.45)),
                              ),
                              child: Text(
                                badges[i],
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  height: 1.15,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniStick(String label, double x, double y, Color accent, AppPalette colors) {
    return Column(
      children: [
        SizedBox(
          width: 42,
          height: 42,
          child: CustomPaint(
            painter: _MiniStickPainter(
              x: x,
              y: y,
              accent: accent,
              wellColor: colors.surfaceElevated,
              borderColor: colors.border,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(label, style: TextStyle(fontSize: 10, color: colors.textMuted)),
      ],
    );
  }

  Widget _miniTrigger(String label, double value, Color accent, AppPalette colors) {
    return Row(
      children: [
        SizedBox(
          width: 20,
          child: Text(label, style: TextStyle(fontSize: 10, color: colors.textMuted)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: value.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: colors.surfaceElevated,
              valueColor: AlwaysStoppedAnimation(accent),
            ),
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 30,
          child: Text(
            '${(value.clamp(0.0, 1.0) * 100).round()}%',
            textAlign: TextAlign.end,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 10,
              color: colors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _driverHealthBar(SystemHealthModel health, AppPalette colors) {
    final ready = health.virtualGamepadAvailable;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  ready ? Icons.check_circle : Icons.warning_amber_rounded,
                  color: ready ? colors.active : colors.amber,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ready
                        ? '${health.virtualGamepadDriver} ready — Steam and Xbox PC will detect the virtual controller.'
                        : '${health.virtualGamepadDriver} not detected yet.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: ready ? colors.active : colors.amber,
                    ),
                  ),
                ),
              ],
            ),
            if (!ready && health.setupSteps.isNotEmpty) ...[
              const SizedBox(height: 6),
              for (final step in health.setupSteps)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: SelectableText(
                    step,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: colors.textMuted,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MiniStickPainter extends CustomPainter {
  final double x;
  final double y;
  final Color accent;
  final Color wellColor;
  final Color borderColor;

  _MiniStickPainter({
    required this.x,
    required this.y,
    required this.accent,
    required this.wellColor,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2;
    canvas.drawCircle(center, radius, Paint()..color = wellColor);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    final dot = Offset(
      center.dx + x.clamp(-1.0, 1.0) * (radius - 5),
      center.dy - y.clamp(-1.0, 1.0) * (radius - 5),
    );
    canvas.drawCircle(dot, 4.5, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _MiniStickPainter old) =>
      old.x != x ||
      old.y != y ||
      old.accent != accent ||
      old.wellColor != wellColor ||
      old.borderColor != borderColor;
}
