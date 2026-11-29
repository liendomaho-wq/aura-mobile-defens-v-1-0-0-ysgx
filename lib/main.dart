import 'package:flutter/material.dart';
import 'screens/pulse_home_screen.dart';
import 'screens/network_guard_screen.dart';
import 'screens/app_audit_screen.dart';
import 'theme/aura_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AuraApp());
}

class AuraApp extends StatelessWidget {
  const AuraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AURA Mobile Defense',
      debugShowCheckedModeBanner: false,
      theme: AuraTheme.darkTheme,
      home: const MainNavigationShell(),
    );
  }
}

class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({super.key});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    PulseHomeScreen(),
    NetworkGuardScreen(),
    AppAuditScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        backgroundColor: AuraTheme.background,
        selectedItemColor: AuraTheme.cyanCore,
        unselectedItemColor: Colors.white38,
        items: const [
          BottomNavigationBarThemeData().type == null
              ? BottomNavigationBarItem(icon: Icon(Icons.show_chart), label: 'PULSE')
              : BottomNavigationBarItem(icon: Icon(Icons.show_chart), label: 'PULSE'),
          BottomNavigationBarItem(icon: Icon(Icons.security_update_good), label: 'FIREWALL'),
          BottomNavigationBarItem(icon: Icon(Icons.apps_outage), label: 'APPS'),
        ],
      ),
    );
  }
}