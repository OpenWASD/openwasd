import 'package:flutter/material.dart';

import '../models/openwasd_models.dart';
import '../theme/app_theme.dart';

/// Right-hand reWASD-style binding inspector for configuring what a selected controller button emits:
/// Virtual Gamepad button, Keyboard key, Mouse click, Shift Layer switch, Macro combo, plus Turbo/Toggle.
class BindingInspector extends StatelessWidget {
  final String selectedButton;
  final String controllerKind;
  final int activeLayerIndex;
  final ButtonBindingModel? binding;
  final ValueChanged<ButtonBindingModel> onChanged;

  const BindingInspector({
    super.key,
    required this.selectedButton,
    required this.controllerKind,
    required this.activeLayerIndex,
    required this.binding,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final current = binding ??
        ButtonBindingModel(
          actions: [OutputActionModel(type: 'gamepad_button', button: selectedButton)],
        );
    final primary = current.actions.isNotEmpty
        ? current.actions.first
        : const OutputActionModel(type: 'disabled');

    final btnTitle = LogicalButton.label(selectedButton, controllerKind: controllerKind);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.cyan.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.cyan.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      btnTitle,
                      style: const TextStyle(
                        color: AppColors.cyan,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      activeLayerIndex == 0 ? 'Main Layer' : 'Shift Layer $activeLayerIndex',
                      style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'OUTPUT ACTION TYPE',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _typeChip('Gamepad', 'gamepad_button', primary.type, () {
                    _updatePrimary(
                      current,
                      OutputActionModel(type: 'gamepad_button', button: selectedButton),
                    );
                  }),
                  _typeChip('Keyboard', 'key', primary.type, () {
                    _updatePrimary(current, const OutputActionModel(type: 'key', key: 'space'));
                  }),
                  _typeChip('Mouse', 'mouse_button', primary.type, () {
                    _updatePrimary(
                      current,
                      const OutputActionModel(type: 'mouse_button', button: 'left'),
                    );
                  }),
                  if (activeLayerIndex == 0)
                    _typeChip('Shift Layer', 'shift_layer', primary.type, () {
                      _updatePrimary(
                        current,
                        const OutputActionModel(type: 'shift_layer', layer: 1, toggle: false),
                      );
                    }),
                  _typeChip('Macro', 'macro', primary.type, () {
                    _updatePrimary(
                      current,
                      const OutputActionModel(
                        type: 'macro',
                        steps: [
                          {
                            'action': {'type': 'gamepad_button', 'button': 'south'},
                            'hold_ms': 60,
                            'delay_after_ms': 30,
                          },
                          {
                            'action': {'type': 'gamepad_button', 'button': 'east'},
                            'hold_ms': 60,
                            'delay_after_ms': 0,
                          },
                        ],
                      ),
                    );
                  }),
                  _typeChip('Disable', 'disabled', primary.type, () {
                    _updatePrimary(current, const OutputActionModel(type: 'disabled'));
                  }),
                ],
              ),
              const SizedBox(height: 16),
              _buildActionDetail(current, primary),
              const Divider(height: 28),
              const Text(
                'ACTIVATOR MODE',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'normal', label: Text('Normal')),
                  ButtonSegment(value: 'turbo', label: Text('Turbo')),
                  ButtonSegment(value: 'toggle', label: Text('Toggle')),
                ],
                selected: {current.activator.mode},
                onSelectionChanged: (sel) {
                  final mode = sel.first;
                  onChanged(
                    ButtonBindingModel(
                      actions: current.actions,
                      activator: ActivatorModeModel(
                        mode: mode,
                        intervalMs: current.activator.intervalMs,
                      ),
                      label: current.label,
                    ),
                  );
                },
              ),
              if (current.activator.mode == 'turbo') ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Rapid-Fire Interval', style: TextStyle(fontSize: 12)),
                    Text(
                      '${current.activator.intervalMs} ms (${(500 / current.activator.intervalMs).toStringAsFixed(1)} Hz)',
                      style: const TextStyle(
                        color: AppColors.amber,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: current.activator.intervalMs.toDouble().clamp(20, 200),
                  min: 20,
                  max: 200,
                  divisions: 36,
                  onChanged: (v) {
                    onChanged(
                      ButtonBindingModel(
                        actions: current.actions,
                        activator: ActivatorModeModel(mode: 'turbo', intervalMs: v.round()),
                        label: current.label,
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionDetail(ButtonBindingModel current, OutputActionModel primary) {
    switch (primary.type) {
      case 'gamepad_button':
        final selected = primary.button ?? LogicalButton.south;
        return DropdownButtonFormField<String>(
          key: ValueKey('gp_${selectedButton}_$selected'),
          isExpanded: true,
          initialValue: LogicalButton.all.contains(selected) ? selected : LogicalButton.south,
          decoration: const InputDecoration(labelText: 'Virtual Xbox / DS4 Button'),
          items: LogicalButton.all
              .map(
                (b) => DropdownMenuItem(
                  value: b,
                  child: Text(LogicalButton.label(b, controllerKind: 'xbox')),
                ),
              )
              .toList(),
          onChanged: (v) {
            if (v != null) {
              _updatePrimary(current, OutputActionModel(type: 'gamepad_button', button: v));
            }
          },
        );
      case 'key':
        final selectedKey = KeyCodes.common.containsKey(primary.key) ? primary.key! : 'space';
        return DropdownButtonFormField<String>(
          key: ValueKey('key_${selectedButton}_$selectedKey'),
          isExpanded: true,
          initialValue: selectedKey,
          decoration: const InputDecoration(labelText: 'Keyboard Key'),
          items: KeyCodes.common.entries
              .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
              .toList(),
          onChanged: (v) {
            if (v != null) {
              _updatePrimary(current, OutputActionModel(type: 'key', key: v));
            }
          },
        );
      case 'mouse_button':
        final mb = primary.button ?? 'left';
        return DropdownButtonFormField<String>(
          key: ValueKey('mb_${selectedButton}_$mb'),
          isExpanded: true,
          initialValue: mb,
          decoration: const InputDecoration(labelText: 'Mouse Button'),
          items: const [
            DropdownMenuItem(value: 'left', child: Text('Left Click')),
            DropdownMenuItem(value: 'right', child: Text('Right Click')),
            DropdownMenuItem(value: 'middle', child: Text('Middle Click')),
            DropdownMenuItem(value: 'back', child: Text('Mouse Back (Side 1)')),
            DropdownMenuItem(value: 'forward', child: Text('Mouse Forward (Side 2)')),
          ],
          onChanged: (v) {
            if (v != null) {
              _updatePrimary(current, OutputActionModel(type: 'mouse_button', button: v));
            }
          },
        );
      case 'shift_layer':
        final layer = primary.layer ?? 1;
        final isToggle = primary.toggle ?? false;
        return Column(
          children: [
            DropdownButtonFormField<int>(
              key: ValueKey('sl_${selectedButton}_$layer'),
              isExpanded: true,
              initialValue: layer.clamp(1, 3),
              decoration: const InputDecoration(labelText: 'Target Shift Layer'),
              items: const [
                DropdownMenuItem(value: 1, child: Text('Shift Layer 1 (Desktop & Media)')),
                DropdownMenuItem(value: 2, child: Text('Shift Layer 2')),
                DropdownMenuItem(value: 3, child: Text('Shift Layer 3')),
              ],
              onChanged: (v) {
                if (v != null) {
                  _updatePrimary(
                    current,
                    OutputActionModel(type: 'shift_layer', layer: v, toggle: isToggle),
                  );
                }
              },
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Toggle Shift Layer', style: TextStyle(fontSize: 13)),
              subtitle: Text(
                isToggle ? 'Tap once to stay on layer' : 'Active only while held',
                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
              value: isToggle,
              onChanged: (v) => _updatePrimary(
                current,
                OutputActionModel(type: 'shift_layer', layer: layer, toggle: v),
              ),
            ),
          ],
        );
      case 'macro':
        final steps = primary.steps ?? [];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Timed Sequence (${steps.length} steps)',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < steps.length; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Text(
                      '#${i + 1}',
                      style: const TextStyle(
                        color: AppColors.cyan,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        OutputActionModel.fromJson(
                          Map<String, dynamic>.from(steps[i]['action'] as Map),
                        ).shortBadge(),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      '${steps[i]['hold_ms']}ms / +${steps[i]['delay_after_ms']}ms',
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 15),
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        final next = [...steps]..removeAt(i);
                        _updatePrimary(current, OutputActionModel(type: 'macro', steps: next));
                      },
                    ),
                  ],
                ),
              ),
            OutlinedButton.icon(
              onPressed: () {
                final next = [
                  ...steps,
                  {
                    'action': {'type': 'gamepad_button', 'button': 'south'},
                    'hold_ms': 50,
                    'delay_after_ms': 30,
                  },
                ];
                _updatePrimary(current, OutputActionModel(type: 'macro', steps: next));
              },
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Add Macro Step'),
            ),
          ],
        );
      default:
        return const Text(
          'This button is currently muted and emits no input.',
          style: TextStyle(color: AppColors.textMuted, fontSize: 12),
        );
    }
  }

  Widget _typeChip(String label, String value, String current, VoidCallback onTap) {
    final selected = value == current;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.cyan.withValues(alpha: 0.25),
      side: BorderSide(color: selected ? AppColors.cyan : AppColors.border),
    );
  }

  void _updatePrimary(ButtonBindingModel current, OutputActionModel nextAction) {
    onChanged(
      ButtonBindingModel(
        actions: [nextAction],
        activator: current.activator,
        label: current.label,
      ),
    );
  }
}
