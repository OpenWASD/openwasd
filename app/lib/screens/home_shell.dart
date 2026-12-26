import 'package:flutter/material.dart';

import '../services/engine_client.dart';
import '../theme/app_theme.dart';
import 'devices_setup_screen.dart';
import 'mapper_screen.dart';
import 'profiles_screen.dart';
import 'sticks_triggers_screen.dart';

class HomeShell extends StatefulWidget {
  final EngineClient client;

  const HomeShell({super.key, required this.client});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.client,
      builder: (context, _) {
        final client = widget.client;
        return Scaffold(
          body: Row(
            children: [
              NavigationRail(
                selectedIndex: _tabIndex,
                onDestinationSelected: (i) => setState(() => _tabIndex = i),
                labelType: NavigationRailLabelType.all,
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Column(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppColors.cyan, AppColors.emerald],
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.gamepad, color: Colors.black, size: 24),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'OpenWASD',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                destinations: const [
                  NavigationRailDestination(
                    icon: Icon(Icons.sports_esports_outlined),
                    selectedIcon: Icon(Icons.sports_esports),
                    label: Text('Mapper'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.show_chart_outlined),
                    selectedIcon: Icon(Icons.show_chart),
                    label: Text('Sticks'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.layers_outlined),
                    selectedIcon: Icon(Icons.layers),
                    label: Text('Profiles'),
                  ),
                  NavigationRailDestination(
                    icon: Icon(Icons.usb_outlined),
                    selectedIcon: Icon(Icons.usb),
                    label: Text('Devices'),
                  ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: Column(
                  children: [
                    _topHeaderBar(client),
                    if (client.lastError != null)
                      Container(
                        width: double.infinity,
                        color: AppColors.amber.withValues(alpha: 0.14),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        child: Text(
                          client.lastError!,
                          style: const TextStyle(color: AppColors.amber, fontSize: 12),
                        ),
                      ),
                    Expanded(
                      child: IndexedStack(
                        index: _tabIndex,
                        children: [
                          MapperScreen(client: client),
                          SticksTriggersScreen(client: client),
                          ProfilesScreen(client: client),
                          DevicesSetupScreen(client: client),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _topHeaderBar(EngineClient client) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          // Engine connection status indicator
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: (client.connected ? AppColors.emerald : AppColors.amber).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: (client.connected ? AppColors.emerald : AppColors.amber).withValues(alpha: 0.5),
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
                  client.connected ? 'Engine Connected' : 'Local Preview Mode',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: client.connected ? AppColors.emerald : AppColors.amber,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          // Active Profile quick switcher
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                value: client.activeProfile.id,
                items: client.profiles
                    .map(
                      (p) => DropdownMenuItem(
                        value: p.id,
                        child: Text(
                          p.name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (id) {
                  if (id != null) client.selectProfile(id);
                },
              ),
            ),
          ),
          const SizedBox(width: 14),
          // Master Remap ON/OFF toggle button (just like reWASD Apply)
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: client.remapEnabled ? AppColors.emerald : AppColors.surfaceElevated,
              foregroundColor: client.remapEnabled ? Colors.black : AppColors.textPrimary,
              side: BorderSide(
                color: client.remapEnabled ? AppColors.emerald : AppColors.border,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            ),
            onPressed: () => client.setRemapEnabled(!client.remapEnabled),
            icon: Icon(
              client.remapEnabled ? Icons.power_settings_new : Icons.play_arrow_rounded,
              size: 18,
            ),
            label: Text(
              client.remapEnabled ? 'REMAP ACTIVE' : 'APPLY REMAP',
              style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.6),
            ),
          ),
        ],
      ),
    );
  }
}
