import 'package:flutter/material.dart';

import '../models/openwasd_models.dart';
import '../services/engine_client.dart';
import '../theme/app_theme.dart';

/// Interactive on-screen controller simulator so users can test Google Stadia (or any controller)
/// mappings, Shift layers, Turbo, Toggle, and Macros live even without hardware plugged in.
class VirtualGamepadPad extends StatelessWidget {
  final EngineClient client;

  const VirtualGamepadPad({super.key, required this.client});

  @override
  Widget build(BuildContext context) {
    final input = client.inputState;
    final out = client.outputFrame;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.sports_esports, color: AppColors.cyan, size: 20),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Interactive Stadia / Universal Test Pad',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                ),
                TextButton.icon(
                  onPressed: client.resetSimulatedInput,
                  icon: const Icon(Icons.restart_alt, size: 16),
                  label: const Text('Release All'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Click buttons to toggle held state (great for testing Stadia Assistant → Shift Layer 1 or Capture → Screenshot).',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
            const SizedBox(height: 14),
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
                  LogicalButton.assistant,
                  LogicalButton.capture,
                  LogicalButton.guide,
                  LogicalButton.dpadUp,
                  LogicalButton.dpadDown,
                  LogicalButton.leftStick,
                ])
                  _simBtn(btn, input),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Right Stick X: ${input.rightStickX.toStringAsFixed(2)}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                      ),
                      Slider(
                        value: input.rightStickX.clamp(-1.0, 1.0),
                        min: -1.0,
                        max: 1.0,
                        onChanged: (v) =>
                            client.updateSimulatedInput(input.copyWith(rightStickX: v)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Right Trigger: ${(input.rightTrigger * 100).round()}%',
                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                      ),
                      Slider(
                        value: input.rightTrigger.clamp(0.0, 1.0),
                        min: 0.0,
                        max: 1.0,
                        onChanged: (v) =>
                            client.updateSimulatedInput(input.copyWith(rightTrigger: v)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _pill(
                  'Active Layer: ${out.activeLayer == 0 ? 'Main' : 'Shift ${out.activeLayer}'}',
                  out.activeLayer == 0 ? AppColors.cyan : AppColors.amber,
                ),
                _pill(
                  'Virtual Gamepad: ${out.gamepadButtons.isEmpty ? 'Idle' : out.gamepadButtons.map((b) => LogicalButton.label(b, controllerKind: 'xbox')).join(', ')}',
                  AppColors.emerald,
                ),
                _pill(
                  'Keys: ${out.heldKeys.isEmpty ? 'None' : out.heldKeys.join(', ')}',
                  AppColors.purple,
                ),
                _pill(
                  'Mouse: ${out.heldMouseButtons.isEmpty && out.mouseDeltaX.abs() < 0.1 ? 'Idle' : '${out.heldMouseButtons.join(',')} dx=${out.mouseDeltaX.toStringAsFixed(1)}'}',
                  AppColors.amber,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _simBtn(String btn, ControllerInputState input) {
    final active = input.buttons.contains(btn);
    final label = LogicalButton.label(btn, controllerKind: client.selectedDevice.kind);
    return FilterChip(
      label: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      selected: active,
      selectedColor: AppColors.cyan.withValues(alpha: 0.3),
      checkmarkColor: AppColors.cyan,
      side: BorderSide(color: active ? AppColors.cyan : AppColors.border),
      onSelected: (next) {
        final nextSet = Set<String>.from(input.buttons);
        if (next) {
          nextSet.add(btn);
        } else {
          nextSet.remove(btn);
        }
        client.updateSimulatedInput(input.copyWith(buttons: nextSet));
      },
    );
  }

  Widget _pill(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Text(
          text,
          style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
        ),
      );
}
