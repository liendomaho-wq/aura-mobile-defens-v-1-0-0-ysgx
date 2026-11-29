import 'package:flutter/material.dart';
import 'screens/pulse_home_screen.dart';
import 'screens/network_guard_screen.dart';
import 'screens/app_audit_screen.dart';
import 'screens/connectivity_screen.dart';
import 'theme/aura_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AuraMobileDefenseApp());
}

class AuraMobileDefenseApp extends StatelessWidget {
  const AuraMobileDefenseApp({super.super});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AURA Mobile Defense',
      debugShowCheckedModeBanner: false,
      theme: AuraTheme.darkTheme,
      home: const MainTabController(),
    );
  }
}

class MainTabController extends StatefulWidget {
  const MainTabController({super.super});

  @override
  State<MainTabController> createState() => _MainTabControllerState();
}

class _MainTabControllerState extends State<MainTabController> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    PulseHomeScreen(),
    NetworkGuardScreen(),
    AppAuditScreen(),
    ConnectivityScreen(),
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
        backgroundColor: AuraTheme.amoledBackground,
        selectedItemColor: AuraTheme.neonCyan,
        unselectedItemColor: Colors.white38,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.show_chart),
            label: 'Pulso',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.security),
            label: 'Red VPN',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.apps),
            label: 'Apps',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.wifi_lock),
            label: 'Wi-Fi/TLS',
          ),
        ],
      ),
    );
  }
}