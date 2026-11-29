import 'package:flutter/material.dart';
import 'screens/pulse_home_screen.dart';
import 'screens/connectivity_screen.dart';
import 'screens/app_audit_screen.dart';
import 'screens/network_guard_screen.dart';
import 'screens/file_inspector_screen.dart';
import 'theme/aura_theme.dart';

void main() {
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
      home: const MainNavigationScreen(),
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const PulseHomeScreen(),
    const ConnectivityScreen(),
    const AppAuditScreen(),
    const NetworkGuardScreen(),
    const FileInspectorScreen(),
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
        backgroundColor: AuraTheme.backgroundDark,
        selectedItemColor: AuraTheme.neonCyan,
        unselectedItemColor: Colors.white38,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarThemeData(label: 'Pulso'),
          BottomNavigationBarThemeData(label: 'Red VPN'),
          BottomNavigationBarThemeData(label: 'Apps'),
          BottomNavigationBarThemeData(label: 'Wi-Fi/TLS'),
          BottomNavigationBarThemeData(label: 'Archivos'),
        ].map((e) => BottomNavigationBarItem(
          icon: const Icon(Icons.security),
          label: e.label,
        )).toList(),
      ),
    );
  }
}