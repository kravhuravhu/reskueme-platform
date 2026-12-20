import 'package:flutter/material.dart';
import 'screens/auth_flow_screens.dart';
import 'screens/reskue_design_lock_screen.dart';
import 'theme/reskue_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ReskueMeApp());
}

class ReskueMeApp extends StatefulWidget {
  const ReskueMeApp({super.key});

  @override
  State<ReskueMeApp> createState() => _ReskueMeAppState();
}

class _ReskueMeAppState extends State<ReskueMeApp> {
  bool _isDark = false;
  SessionAccount? _account;

  void _toggleDark() {
    setState(() {
      _isDark = !_isDark;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ReskueMe',
      debugShowCheckedModeBanner: false,
      theme: buildReskueTheme(dark: false),
      darkTheme: buildReskueTheme(dark: true),
      themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
      home: _account == null
          ? SplashAndLandingScreen(
              isDark: _isDark,
              onToggleDark: _toggleDark,
              onAuthenticated: (SessionAccount acc) {
                setState(() => _account = acc);
              },
            )
          : ReskueDesignLockScreen(
              isDark: _isDark,
              onToggleDark: _toggleDark,
              account: _account!,
              onSignOut: () {
                setState(() => _account = null);
              },
            ),
    );
  }
}
