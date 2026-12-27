import 'package:flutter/material.dart';

import '../models/openwasd_models.dart';
import '../services/engine_client.dart';
import '../theme/app_theme.dart';

/// Streamlined, focused single-screen controller converter:
/// 1. Detect connected Bluetooth & USB controllers automatically
/// 2. Choose the target controller profile (e.g., Xbox 360 for Steam & Xbox PC)
/// 3. Start converting + verify live physical input & virtual output in real time
class HomeShell extends StatefulWidget {
  final EngineClient client;

  const HomeShell({super.key, required this.client});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  bool _showTestPad = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.client,
      builder: (context, _) {
        final client = widget.client;
        final physical = client.physicalDevices;
        final activeProfile = client.activeProfile;

        return Scaffold(
          body: Column(
            children: [
              _topBar(client),
              if (client.lastError != null)
                Container(
                  width: double.infinity,
                  color: AppColors.amber.withValues(alpha: 0.14),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, size: 16, color: AppColors.amber),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          client.lastError!,
                          style: const TextStyle(color: AppColors.amber, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1080),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final wide = constraints.maxWidth >= 780;
                              final controllersCard = _detectedControllersCard(client, physical);
                              final targetCard = _targetProfileCard(client, activeProfile);
                              if (wide) {
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(flex: 5, child: controllersCard),
                                    const SizedBox(width: 16),
                                    Expanded(flex: 5, child: targetCard),
                                  ],
                                );
                              }
                              return Column(
                                children: [
                                  controllersCard,
                                  const SizedBox(height: 16),
                                  targetCard,
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 16),
                          _liveInputMonitorCard(client),
                          const SizedBox(height: 16),
                          _driverHealthBar(client.health),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _topBar(EngineClient client) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [AppColors.cyan, AppColors.emerald]),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.gamepad, color: Colors.black, size: 22),
          ),
          const SizedBox(width: 12),
          const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'OpenWASD',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, height: 1.1),
              ),
              Text(
                'Universal Controller Converter',
                style: TextStyle(color: AppColors.textMuted, fontSize: 11),
              ),
            ],
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: (client.connected ? AppColors.emerald : AppColors.amber)
                  .withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: (client.connected ? AppColors.emerald : AppColors.amber)
                    .withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: client.connected ? AppColors.emerald : AppColors.amber,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  client.connected ? 'Engine Connected' : 'Local Preview',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: client.connected ? AppColors.emerald : AppColors.amber,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton.icon(
            onPressed: client.scanDevices,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Scan'),
          ),
        ],
      ),
    );
  }

  Widget _detectedControllersCard(EngineClient client, List<DeviceInfo> physical) {
    final sim = client.simulatedDevice;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _stepBadge('1'),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Connected Controller (Bluetooth / USB)',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Controllers plugged in via USB cable or paired over Bluetooth appear automatically.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
            const SizedBox(height: 14),
            if (physical.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.bg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.bluetooth_searching, size: 32, color: AppColors.textMuted),
                    SizedBox(height: 8),
                    Text(
                      'No controller detected yet',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Turn on your Bluetooth controller (e.g. Google Stadia) or plug in a USB cable.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              )
            else
              for (final dev in physical) _controllerTile(client, dev),
            if (sim != null) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () {
                    setState(() => _showTestPad = !_showTestPad);
                    if (_showTestPad) {
                      client.selectDevice(sim.id);
                    } else if (physical.isNotEmpty) {
                      client.selectDevice(physical.first.id);
                    }
                  },
                  icon: Icon(
                    _showTestPad ? Icons.visibility_off_outlined : Icons.science_outlined,
                    size: 16,
                  ),
                  label: Text(
                    _showTestPad ? 'Hide Virtual Test Pad' : 'Test with Virtual Pad',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
              if (_showTestPad) _controllerTile(client, sim),
            ],
          ],
        ),
      ),
    );
  }

  Widget _controllerTile(EngineClient client, DeviceInfo dev) {
    final selected = dev.id == client.selectedDeviceId;
    final isBt = dev.connection == 'bluetooth';
    final isUsb = dev.connection == 'usb';
    final connLabel = dev.isSimulated
        ? 'VIRTUAL TEST'
        : isBt
            ? 'BLUETOOTH'
            : isUsb
                ? 'USB CABLE'
                : 'CONNECTED';
    final connColor = dev.isSimulated
        ? AppColors.amber
        : isBt
            ? AppColors.cyan
            : AppColors.emerald;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? AppColors.cyan.withValues(alpha: 0.12) : AppColors.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? AppColors.cyan : AppColors.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: () => client.selectDevice(dev.id),
          leading: CircleAvatar(
            backgroundColor: connColor.withValues(alpha: 0.16),
            child: Icon(
              dev.isSimulated
                  ? Icons.science
                  : isBt
                      ? Icons.bluetooth_connected
                      : Icons.usb,
              color: connColor,
              size: 20,
            ),
          ),
          title: Text(
            dev.name,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _tag(connLabel, connColor),
                Text(
                  'VID:PID ${dev.vidPidHex}',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          trailing: Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: selected ? AppColors.cyan : AppColors.textMuted,
          ),
        ),
      ),
    );
  }

  Widget _targetProfileCard(EngineClient client, RemapProfileModel activeProfile) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _stepBadge('2'),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Map To Controller Profile',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Pick what controller Steam, Xbox PC, and games should see.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
            const SizedBox(height: 14),
            for (final profile in client.profiles) _profileOptionTile(client, profile),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: client.remapEnabled ? AppColors.emerald : AppColors.cyan,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => client.setRemapEnabled(!client.remapEnabled),
                icon: Icon(
                  client.remapEnabled ? Icons.stop_circle_outlined : Icons.play_arrow_rounded,
                  size: 22,
                ),
                label: Text(
                  client.remapEnabled
                      ? 'ACTIVE: CONVERTING TO ${RemapProfileModel.targetLabel(activeProfile.target).toUpperCase()}'
                      : 'START CONVERTING',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _profileOptionTile(EngineClient client, RemapProfileModel profile) {
    final selected = profile.id == client.activeProfile.id;
    final isRecommended = profile.id == 'preset-xbox360' || profile.target == 'xbox360';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? AppColors.emerald.withValues(alpha: 0.12) : AppColors.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? AppColors.emerald : AppColors.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: () => client.selectProfile(profile.id),
          leading: Icon(
            profile.target == 'keyboard_mouse' ? Icons.keyboard : Icons.sports_esports,
            color: selected ? AppColors.emerald : AppColors.textMuted,
          ),
          title: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                profile.name,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              if (isRecommended) _tag('RECOMMENDED', AppColors.emerald),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              profile.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ),
          trailing: Icon(
            selected ? Icons.check_circle : Icons.radio_button_off,
            color: selected ? AppColors.emerald : AppColors.textMuted,
          ),
        ),
      ),
    );
  }

  Widget _liveInputMonitorCard(EngineClient client) {
    final inp = client.inputState;
    final out = client.outputFrame;
    final device = client.selectedDevice;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.sensors, size: 18, color: AppColors.cyan),
                const SizedBox(width: 8),
                const Text(
                  'Live Input & Output Monitor',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
                const Spacer(),
                Text(
                  device.name,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 680;
                final inputBox = _ioPanel(
                  title: 'DETECTED INPUT',
                  accent: AppColors.cyan,
                  lx: inp.leftStickX,
                  ly: inp.leftStickY,
                  rx: inp.rightStickX,
                  ry: inp.rightStickY,
                  lt: inp.leftTrigger,
                  rt: inp.rightTrigger,
                  badges: inp.buttons
                      .map((b) => LogicalButton.label(b, controllerKind: device.kind))
                      .toList(),
                );
                final outputBox = _ioPanel(
                  title:
                      'VIRTUAL OUTPUT (${RemapProfileModel.targetLabel(client.activeProfile.target).toUpperCase()})',
                  accent: AppColors.emerald,
                  lx: out.leftStickX,
                  ly: out.leftStickY,
                  rx: out.rightStickX,
                  ry: out.rightStickY,
                  lt: out.leftTrigger,
                  rt: out.rightTrigger,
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
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Icon(Icons.arrow_forward_rounded, color: AppColors.textMuted),
                      ),
                      Expanded(child: outputBox),
                    ],
                  );
                }
                return Column(
                  children: [
                    inputBox,
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Icon(Icons.arrow_downward_rounded, color: AppColors.textMuted),
                    ),
                    outputBox,
                  ],
                );
              },
            ),
            if (_showTestPad && device.isSimulated) ...[
              const Divider(height: 24),
              Row(
                children: [
                  const Text(
                    'Virtual Test Controls',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: client.resetSimulatedInput,
                    child: const Text('Release All'),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final btn in [
                    LogicalButton.south,
                    LogicalButton.east,
                    LogicalButton.west,
                    LogicalButton.north,
                    LogicalButton.leftBumper,
                    LogicalButton.rightBumper,
                    LogicalButton.guide,
                    LogicalButton.dpadUp,
                    LogicalButton.dpadDown,
                  ])
                    FilterChip(
                      label: Text(LogicalButton.label(btn, controllerKind: device.kind)),
                      selected: inp.buttons.contains(btn),
                      onSelected: (down) {
                        final next = Set<String>.from(inp.buttons);
                        if (down) {
                          next.add(btn);
                        } else {
                          next.remove(btn);
                        }
                        client.updateSimulatedInput(inp.copyWith(buttons: next));
                      },
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _ioPanel({
    required String title,
    required Color accent,
    required double lx,
    required double ly,
    required double rx,
    required double ry,
    required double lt,
    required double rt,
    required List<String> badges,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: accent,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _miniStick('LS', lx, ly, accent),
              const SizedBox(width: 12),
              _miniStick('RS', rx, ry, accent),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  children: [
                    _miniTrigger('LT', lt, accent),
                    const SizedBox(height: 8),
                    _miniTrigger('RT', rt, accent),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: badges.isEmpty
                ? [
                    const Text(
                      'Press any button on your controller to test...',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ]
                : badges.map((label) => _tag(label, accent)).toList(),
          ),
        ],
      ),
    );
  }

  Widget _miniStick(String label, double x, double y, Color accent) {
    return Column(
      children: [
        SizedBox(
          width: 48,
          height: 48,
          child: CustomPaint(
            painter: _MiniStickPainter(x: x, y: y, accent: accent),
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
      ],
    );
  }

  Widget _miniTrigger(String label, double value, Color accent) {
    return Row(
      children: [
        SizedBox(
          width: 22,
          child: Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: value.clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: AppColors.surfaceElevated,
              valueColor: AlwaysStoppedAnimation(accent),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 34,
          child: Text(
            '${(value.clamp(0.0, 1.0) * 100).round()}%',
            textAlign: TextAlign.end,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
          ),
        ),
      ],
    );
  }

  Widget _driverHealthBar(SystemHealthModel health) {
    final ready = health.virtualGamepadAvailable;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  ready ? Icons.check_circle : Icons.warning_amber_rounded,
                  color: ready ? AppColors.emerald : AppColors.amber,
                  size: 18,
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
                      color: ready ? AppColors.emerald : AppColors.amber,
                    ),
                  ),
                ),
              ],
            ),
            if (!ready && health.setupSteps.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final step in health.setupSteps)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: SelectableText(
                    step,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _stepBadge(String num) => Container(
        width: 24,
        height: 24,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.cyan.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.cyan.withValues(alpha: 0.5)),
        ),
        child: Text(
          num,
          style: const TextStyle(
            color: AppColors.cyan,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
      );

  Widget _tag(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Text(
          text,
          style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700),
        ),
      );
}

class _MiniStickPainter extends CustomPainter {
  final double x;
  final double y;
  final Color accent;

  _MiniStickPainter({required this.x, required this.y, required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2;
    canvas.drawCircle(center, radius, Paint()..color = AppColors.surfaceElevated);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppColors.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    final dot = Offset(
      center.dx + x.clamp(-1.0, 1.0) * (radius - 6),
      center.dy - y.clamp(-1.0, 1.0) * (radius - 6),
    );
    canvas.drawCircle(dot, 5, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _MiniStickPainter old) =>
      old.x != x || old.y != y || old.accent != accent;
}
