import 'package:flutter/material.dart';

import '../models/openwasd_models.dart';
import '../services/engine_client.dart';
import '../theme/app_theme.dart';
import '../widgets/virtual_gamepad_pad.dart';

/// Connected Controllers, OS Driver Diagnostics (ViGEmBus/HidHide on Windows,
/// uinput/udev on Linux, Accessibility on macOS), and Live Virtual Test Pad.
class DevicesSetupScreen extends StatelessWidget {
  final EngineClient client;

  const DevicesSetupScreen({super.key, required this.client});

  @override
  Widget build(BuildContext context) {
    final health = client.health;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Controllers & OS Driver Setup',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              OutlinedButton.icon(
                onPressed: client.scanDevices,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Scan USB / Bluetooth'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Connected Devices Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'DETECTED CONTROLLERS',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final dev in client.devices) _deviceTile(dev),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          // Interactive Virtual Stadia / Universal Test Pad
          VirtualGamepadPad(client: client),
          const SizedBox(height: 14),
          // OS Driver Health Check Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.health_and_safety, color: AppColors.cyan, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'System Driver Health (${health.os.toUpperCase()})',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _healthRow(
                    'Virtual Gamepad Emulation',
                    health.virtualGamepadDriver,
                    health.virtualGamepadAvailable,
                  ),
                  const SizedBox(height: 8),
                  _healthRow(
                    'Physical Device Hiding (No Double Input)',
                    health.deviceHidingDriver,
                    health.deviceHidingAvailable,
                  ),
                  const SizedBox(height: 8),
                  _healthRow(
                    'Keyboard & Mouse Synthesis',
                    'OS Native Input API',
                    health.keyboardMouseAvailable,
                  ),
                  if (health.warnings.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    for (final w in health.warnings)
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.amber.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.amber.withValues(alpha: 0.45)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.warning_amber_rounded,
                                color: AppColors.amber, size: 18),
                            const SizedBox(width: 8),
                            Expanded(child: Text(w, style: const TextStyle(fontSize: 12))),
                          ],
                        ),
                      ),
                  ],
                  if (health.setupSteps.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'SETUP INSTRUCTIONS',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final step in health.setupSteps)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: SelectableText(
                          step,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _deviceTile(DeviceInfo dev) {
    final selected = dev.id == client.selectedDeviceId;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? AppColors.cyan.withValues(alpha: 0.12) : AppColors.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: selected ? AppColors.cyan : AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: () => client.selectDevice(dev.id),
          leading: Icon(
            dev.connection == 'bluetooth'
                ? Icons.bluetooth_connected
                : dev.isSimulated
                    ? Icons.science
                    : Icons.usb,
            color: selected ? AppColors.cyan : AppColors.textMuted,
          ),
          title: Text(dev.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          subtitle: Text(
            'VID:PID ${dev.vidPidHex}  •  Type: ${dev.kind}  •  Connection: ${dev.connection}',
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          trailing: selected
              ? const Chip(
                  label:
                      Text('SELECTED', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
                  backgroundColor: Color(0x3306B6D4),
                )
              : TextButton(
                  onPressed: () => client.selectDevice(dev.id),
                  child: const Text('Use'),
                ),
        ),
      ),
    );
  }

  Widget _healthRow(String title, String driver, bool ok) {
    return Row(
      children: [
        Icon(
          ok ? Icons.check_circle : Icons.info_outline,
          color: ok ? AppColors.emerald : AppColors.amber,
          size: 18,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        ),
        Text(driver, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
      ],
    );
  }
}
