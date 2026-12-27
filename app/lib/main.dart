import 'package:flutter/material.dart';

import 'screens/home_shell.dart';
import 'services/engine_client.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const OpenWasdApp());
}

class OpenWasdApp extends StatefulWidget {
  final EngineClient? client;
  final ThemeMode initialThemeMode;

  const OpenWasdApp({
    super.key,
    this.client,
    this.initialThemeMode = ThemeMode.dark,
  });

  @override
  State<OpenWasdApp> createState() => _OpenWasdAppState();
}

class _OpenWasdAppState extends State<OpenWasdApp> {
  late final EngineClient _client;
  late final bool _ownsClient;
  late ThemeMode _themeMode;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.initialThemeMode;
    if (widget.client != null) {
      _client = widget.client!;
      _ownsClient = false;
    } else {
      _client = EngineClient();
      _ownsClient = true;
    }
  }

  @override
  void dispose() {
    if (_ownsClient) {
      _client.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OpenWASD — Free Cross-Platform Controller Remapper',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: _themeMode,
      home: HomeShell(
        client: _client,
        isLightMode: _themeMode == ThemeMode.light,
        onThemeChanged: (isLight) {
          setState(() {
            _themeMode = isLight ? ThemeMode.light : ThemeMode.dark;
          });
        },
      ),
    );
  }
}
