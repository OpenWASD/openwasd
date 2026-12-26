import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/openwasd_models.dart';
import '../services/engine_client.dart';
import '../theme/app_theme.dart';
import '../widgets/curve_editor.dart';

/// Analog Stick Deadzones, Response Curves, Mouse/WASD conversion, and Hair-Trigger tuning.
class SticksTriggersScreen extends StatefulWidget {
  final EngineClient client;

  const SticksTriggersScreen({super.key, required this.client});

  @override
  State<SticksTriggersScreen> createState() => _SticksTriggersScreenState();
}

class _SticksTriggersScreenState extends State<SticksTriggersScreen> {
  int _layerIndex = 0;

  @override
  Widget build(BuildContext context) {
    final profile = widget.client.activeProfile;
    final layer = profile.layerAt(_layerIndex);
    final inp = widget.client.inputState;
    final leftMag = math.sqrt(inp.leftStickX * inp.leftStickX + inp.leftStickY * inp.leftStickY);
    final rightMag =
        math.sqrt(inp.rightStickX * inp.rightStickX + inp.rightStickY * inp.rightStickY);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Analog Sticks & Triggers',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 16),
              DropdownButton<int>(
                value: _layerIndex,
                items: profile.layers
                    .map((l) => DropdownMenuItem(value: l.index, child: Text(l.name)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _layerIndex = v);
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, c) {
              final twoCol = c.maxWidth >= 820;
              final leftCard = _stickCard(
                title: 'Left Stick',
                accent: AppColors.cyan,
                cfg: layer.leftStick,
                liveMag: leftMag,
                onChanged: (next) => _saveLayer(profile, layer.copyWith(leftStick: next)),
              );
              final rightCard = _stickCard(
                title: 'Right Stick',
                accent: AppColors.emerald,
                cfg: layer.rightStick,
                liveMag: rightMag,
                onChanged: (next) => _saveLayer(profile, layer.copyWith(rightStick: next)),
              );
              if (twoCol) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: leftCard),
                    const SizedBox(width: 14),
                    Expanded(child: rightCard),
                  ],
                );
              }
              return Column(children: [leftCard, const SizedBox(height: 14), rightCard]);
            },
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, c) {
              final twoCol = c.maxWidth >= 820;
              final lt = _triggerCard(
                title: 'Left Trigger (L2 / LT)',
                cfg: layer.leftTrigger,
                liveVal: inp.leftTrigger,
                onChanged: (next) => _saveLayer(profile, layer.copyWith(leftTrigger: next)),
              );
              final rt = _triggerCard(
                title: 'Right Trigger (R2 / RT)',
                cfg: layer.rightTrigger,
                liveVal: inp.rightTrigger,
                onChanged: (next) => _saveLayer(profile, layer.copyWith(rightTrigger: next)),
              );
              if (twoCol) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: lt),
                    const SizedBox(width: 14),
                    Expanded(child: rt),
                  ],
                );
              }
              return Column(children: [lt, const SizedBox(height: 14), rt]);
            },
          ),
        ],
      ),
    );
  }

  Widget _stickCard({
    required String title,
    required Color accent,
    required StickConfigModel cfg,
    required double liveMag,
    required ValueChanged<StickConfigModel> onChanged,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 205,
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('${title}_mode_${cfg.outputMode}'),
                    isExpanded: true,
                    initialValue: cfg.outputMode,
                    decoration: const InputDecoration(
                      isDense: true,
                      labelText: 'Output Mode',
                    ),
                    items: const [
                      DropdownMenuItem(value: 'left_stick', child: Text('Virtual Left Stick')),
                      DropdownMenuItem(value: 'right_stick', child: Text('Virtual Right Stick')),
                      DropdownMenuItem(value: 'mouse', child: Text('Mouse Pointer / Aim')),
                      DropdownMenuItem(value: 'wasd_keys', child: Text('WASD Keys')),
                      DropdownMenuItem(value: 'arrow_keys', child: Text('Arrow Keys')),
                      DropdownMenuItem(value: 'disabled', child: Text('Disabled')),
                    ],
                    onChanged: (v) {
                      if (v != null) onChanged(cfg.copyWith(outputMode: v));
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ResponseCurveChart(config: cfg, liveMagnitude: liveMag, accent: accent),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final preset in ['linear', 'smooth', 'aggressive', 'delayed', 'precision'])
                  ChoiceChip(
                    label: Text(
                      preset[0].toUpperCase() + preset.substring(1),
                      style: const TextStyle(fontSize: 12),
                    ),
                    selected: cfg.curve == preset,
                    selectedColor: accent.withValues(alpha: 0.25),
                    onSelected: (_) => onChanged(cfg.copyWith(curve: preset)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _labeledSlider(
              'Inner Deadzone',
              '${(cfg.innerDeadzone * 100).round()}%',
              cfg.innerDeadzone.clamp(0.0, 0.5),
              0.0,
              0.5,
              (v) => onChanged(cfg.copyWith(innerDeadzone: v)),
            ),
            _labeledSlider(
              'Outer Saturation',
              '${(cfg.outerDeadzone * 100).round()}%',
              cfg.outerDeadzone.clamp(0.55, 1.0),
              0.55,
              1.0,
              (v) => onChanged(cfg.copyWith(outerDeadzone: v)),
            ),
            _labeledSlider(
              'Sensitivity',
              '${cfg.sensitivity.toStringAsFixed(2)}×',
              cfg.sensitivity.clamp(0.3, 2.5),
              0.3,
              2.5,
              (v) => onChanged(cfg.copyWith(sensitivity: v)),
            ),
            if (cfg.outputMode == 'mouse')
              _labeledSlider(
                'Mouse Speed',
                '${cfg.mouseSpeed.round()} px/tick',
                cfg.mouseSpeed.clamp(4, 40),
                4,
                40,
                (v) => onChanged(cfg.copyWith(mouseSpeed: v)),
              ),
            Row(
              children: [
                Expanded(
                  child: CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('Invert X', style: TextStyle(fontSize: 12)),
                    value: cfg.invertX,
                    onChanged: (v) => onChanged(cfg.copyWith(invertX: v ?? false)),
                  ),
                ),
                Expanded(
                  child: CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('Invert Y', style: TextStyle(fontSize: 12)),
                    value: cfg.invertY,
                    onChanged: (v) => onChanged(cfg.copyWith(invertY: v ?? false)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _triggerCard({
    required String title,
    required TriggerConfigModel cfg,
    required double liveVal,
    required ValueChanged<TriggerConfigModel> onChanged,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 195,
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('${title}_tmode_${cfg.outputMode}'),
                    isExpanded: true,
                    initialValue: cfg.outputMode,
                    decoration: const InputDecoration(isDense: true, labelText: 'Output'),
                    items: const [
                      DropdownMenuItem(value: 'left_trigger', child: Text('Virtual LT')),
                      DropdownMenuItem(value: 'right_trigger', child: Text('Virtual RT')),
                      DropdownMenuItem(value: 'mouse_left', child: Text('Mouse Left Click')),
                      DropdownMenuItem(value: 'mouse_right', child: Text('Mouse Right Click')),
                      DropdownMenuItem(value: 'key_space', child: Text('Spacebar')),
                      DropdownMenuItem(value: 'disabled', child: Text('Disabled')),
                    ],
                    onChanged: (v) {
                      if (v != null) onChanged(cfg.copyWith(outputMode: v));
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: liveVal.clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: AppColors.bg,
                valueColor: const AlwaysStoppedAnimation(AppColors.amber),
              ),
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Instant Hair-Trigger Mode', style: TextStyle(fontSize: 13)),
              subtitle: const Text(
                'Snaps immediately to 100% pull as soon as deadzone is passed',
                style: TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
              value: cfg.hairTrigger,
              onChanged: (v) => onChanged(cfg.copyWith(hairTrigger: v)),
            ),
            _labeledSlider(
              'Trigger Deadzone',
              '${(cfg.deadzone * 100).round()}%',
              cfg.deadzone.clamp(0.0, 0.5),
              0.0,
              0.5,
              (v) => onChanged(cfg.copyWith(deadzone: v)),
            ),
            if (!cfg.hairTrigger)
              _labeledSlider(
                'Full-Pull Threshold',
                '${(cfg.fullPullThreshold * 100).round()}%',
                cfg.fullPullThreshold.clamp(0.2, 1.0),
                0.2,
                1.0,
                (v) => onChanged(cfg.copyWith(fullPullThreshold: v)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _labeledSlider(
    String label,
    String valueLabel,
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged,
  ) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
            Text(valueLabel, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ],
        ),
        Slider(value: value, min: min, max: max, onChanged: onChanged),
      ],
    );
  }

  void _saveLayer(RemapProfileModel profile, ShiftLayerModel updated) {
    final nextLayers = profile.layers.map((l) => l.index == updated.index ? updated : l).toList();
    widget.client.saveProfile(profile.copyWith(layers: nextLayers));
  }
}
