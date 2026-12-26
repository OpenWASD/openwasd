import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/openwasd_models.dart';
import '../services/engine_client.dart';
import '../theme/app_theme.dart';

/// Profiles library: activate presets (Stadia -> Xbox 360, DS4, Steam KB+Mouse, FPS),
/// duplicate/create custom game profiles, configure virtual target, and import/export JSON.
class ProfilesScreen extends StatelessWidget {
  final EngineClient client;

  const ProfilesScreen({super.key, required this.client});

  @override
  Widget build(BuildContext context) {
    final active = client.activeProfile;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Profiles & Presets',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Portable JSON profiles shared cleanly across Windows, Linux, and macOS.',
                      style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _showImportExportDialog(context, active),
                icon: const Icon(Icons.code, size: 16),
                label: const Text('Import / Export JSON'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () => _duplicateActive(context, active),
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Duplicate Active'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Active profile target & hiding settings
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 20,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 280,
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('target_${active.id}_${active.target}'),
                      isExpanded: true,
                      initialValue: active.target,
                      decoration: const InputDecoration(labelText: 'Virtual Output Device'),
                      items: const [
                        DropdownMenuItem(
                          value: 'hybrid_xbox_kb_mouse',
                          child: Text('Virtual Xbox 360 + KB/Mouse'),
                        ),
                        DropdownMenuItem(value: 'xbox360', child: Text('Virtual Xbox 360 Only')),
                        DropdownMenuItem(
                          value: 'dual_shock4',
                          child: Text('Virtual PlayStation DS4'),
                        ),
                        DropdownMenuItem(
                          value: 'keyboard_mouse',
                          child: Text('Keyboard & Mouse Only'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) client.saveProfile(active.copyWith(target: v));
                      },
                    ),
                  ),
                  SizedBox(
                    width: 260,
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Hide Physical Controller', style: TextStyle(fontSize: 13)),
                      subtitle: const Text(
                        'Avoids double input in games',
                        style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),
                      value: active.hidePhysicalDevice,
                      onChanged: (v) =>
                          client.saveProfile(active.copyWith(hidePhysicalDevice: v)),
                    ),
                  ),
                  SizedBox(
                    width: 240,
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Pass-through Rumble', style: TextStyle(fontSize: 13)),
                      subtitle: const Text(
                        'Forward haptics to real pad',
                        style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),
                      value: active.passThroughRumble,
                      onChanged: (v) =>
                          client.saveProfile(active.copyWith(passThroughRumble: v)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final p in client.profiles) _profileCard(context, p, p.id == active.id),
            ],
          ),
        ],
      ),
    );
  }

  Widget _profileCard(BuildContext context, RemapProfileModel p, bool isActive) {
    return SizedBox(
      width: 340,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: isActive ? AppColors.cyan : AppColors.border,
            width: isActive ? 1.8 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => client.selectProfile(p.id),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        p.name,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                    ),
                    if (isActive)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.cyan.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'ACTIVE',
                          style: TextStyle(
                            color: AppColors.cyan,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  p.description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 12, height: 1.35),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        RemapProfileModel.targetLabel(p.target),
                        style: const TextStyle(fontSize: 11, color: AppColors.emerald),
                      ),
                    ),
                    const Spacer(),
                    if (client.profiles.length > 1)
                      IconButton(
                        tooltip: 'Delete profile',
                        icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.coral),
                        onPressed: () => client.deleteProfile(p.id),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _duplicateActive(BuildContext context, RemapProfileModel active) {
    final ctrl = TextEditingController(text: '${active.name} (Custom)');
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Custom Profile'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Profile Name'),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final name = ctrl.text.trim();
              if (name.isEmpty) return;
              final newId = 'custom-${DateTime.now().millisecondsSinceEpoch}';
              final copy = active.copyWith(id: newId, name: name);
              client.saveProfile(copy);
              client.selectProfile(newId);
              Navigator.pop(ctx);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  void _showImportExportDialog(BuildContext context, RemapProfileModel active) {
    final pretty = const JsonEncoder.withIndent('  ').convert(active.toJson());
    final ctrl = TextEditingController(text: pretty);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import / Export Profile JSON'),
        content: SizedBox(
          width: 560,
          height: 360,
          child: TextField(
            controller: ctrl,
            maxLines: null,
            expands: true,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: ctrl.text));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Profile JSON copied to clipboard')),
              );
            },
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Copy JSON'),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          FilledButton(
            onPressed: () {
              try {
                final map = jsonDecode(ctrl.text) as Map<String, dynamic>;
                final imported = RemapProfileModel.fromJson(map);
                client.saveProfile(imported);
                client.selectProfile(imported.id);
                Navigator.pop(ctx);
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Invalid JSON: $e')),
                );
              }
            },
            child: const Text('Import & Activate'),
          ),
        ],
      ),
    );
  }
}
