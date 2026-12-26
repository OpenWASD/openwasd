import 'package:flutter/material.dart';

import '../models/openwasd_models.dart';
import '../services/engine_client.dart';
import '../theme/app_theme.dart';
import '../widgets/binding_inspector.dart';
import '../widgets/controller_canvas.dart';

/// Main interactive controller remapper screen:
/// Shift Layer tabs + clickable ControllerCanvas + BindingInspector + live output bar.
class MapperScreen extends StatefulWidget {
  final EngineClient client;

  const MapperScreen({super.key, required this.client});

  @override
  State<MapperScreen> createState() => _MapperScreenState();
}

class _MapperScreenState extends State<MapperScreen> {
  int _editingLayerIndex = 0;
  String _selectedButton = LogicalButton.assistant;

  @override
  Widget build(BuildContext context) {
    final profile = widget.client.activeProfile;
    final device = widget.client.selectedDevice;
    final layer = profile.layerAt(_editingLayerIndex);
    final baseLayer = profile.layerAt(0);
    final out = widget.client.outputFrame;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Shift layer selector bar
          Row(
            children: [
              const Text(
                'SHIFT LAYERS',
                style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.9,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final l in profile.layers) _layerTab(l, out.activeLayer == l.index),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  'Output: ${RemapProfileModel.targetLabel(profile.target)}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Main split: Interactive controller diagram (left) + Binding Inspector (right)
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 860;
                final canvasCard = Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                device.name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'VID:PID ${device.vidPidHex}',
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                color: AppColors.textMuted,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Flexible(
                              child: Text(
                                'Click any button to remap',
                                textAlign: TextAlign.end,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: ControllerCanvas(
                            controllerKind: device.kind,
                            activeLayer: layer,
                            baseLayer: baseLayer,
                            inputState: widget.client.inputState,
                            selectedButton: _selectedButton,
                            onSelectButton: (b) => setState(() => _selectedButton = b),
                          ),
                        ),
                        const SizedBox(height: 8),
                        _liveOutputStrip(out),
                      ],
                    ),
                  ),
                );

                final inspector = BindingInspector(
                  selectedButton: _selectedButton,
                  controllerKind: device.kind,
                  activeLayerIndex: _editingLayerIndex,
                  binding: layer.buttons[_selectedButton] ??
                      (_editingLayerIndex == 0 ? null : baseLayer.buttons[_selectedButton]),
                  onChanged: (nextBinding) => _saveButtonBinding(profile, nextBinding),
                );

                if (wide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 3, child: canvasCard),
                      const SizedBox(width: 14),
                      SizedBox(width: 340, child: inspector),
                    ],
                  );
                }
                return ListView(
                  children: [
                    SizedBox(height: 400, child: canvasCard),
                    const SizedBox(height: 12),
                    inspector,
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _layerTab(ShiftLayerModel l, bool isLiveActive) {
    final color = AppColors.fromHex(l.colorHex);
    final selected = _editingLayerIndex == l.index;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => setState(() => _editingLayerIndex = l.index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.22) : AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? color : AppColors.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: isLiveActive ? color : color.withValues(alpha: 0.35),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              l.name,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? AppColors.textPrimary : AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _liveOutputStrip(VirtualOutputFrame out) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.bolt, size: 15, color: AppColors.emerald),
          const SizedBox(width: 6),
          Text(
            'LIVE VIRTUAL OUTPUT',
            style: TextStyle(
              color: AppColors.emerald.withValues(alpha: 0.9),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              'Layer ${out.activeLayer}  •  '
              'Gamepad: ${out.gamepadButtons.isEmpty ? '—' : out.gamepadButtons.map((b) => LogicalButton.label(b, controllerKind: 'xbox')).join(' ')}  •  '
              'Keys: ${out.heldKeys.isEmpty ? '—' : out.heldKeys.join('+')}  •  '
              'Mouse: ${out.heldMouseButtons.isEmpty ? '—' : out.heldMouseButtons.join(',')}',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  void _saveButtonBinding(RemapProfileModel profile, ButtonBindingModel nextBinding) {
    final nextLayers = profile.layers.map((l) {
      if (l.index != _editingLayerIndex) return l;
      final nextButtons = Map<String, ButtonBindingModel>.from(l.buttons);
      nextButtons[_selectedButton] = nextBinding;
      return l.copyWith(buttons: nextButtons);
    }).toList();
    widget.client.saveProfile(profile.copyWith(layers: nextLayers));
  }
}
