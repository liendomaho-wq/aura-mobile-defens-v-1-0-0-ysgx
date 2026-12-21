import 'package:material_ui/material_ui.dart';
import 'screens/pulse_home_screen.dart';
import 'screens/network_guard_screen.dart';
import 'screens/app_audit_screen.dart';
import 'screens/connectivity_screen.dart';
import 'screens/file_inspector_screen.dart';
import 'theme/aura_theme.dart';

void main() {
  runApp(const AuraMobileDefenseApp());
}

typedef AuraApp = AuraMobileDefenseApp;

class AuraMobileDefenseApp extends StatelessWidget {
  const AuraMobileDefenseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Aura Mo',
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
  int _pulseRefreshTick = 0;

  void _switchTab(int index) {
    setState(() {
      _currentIndex = index;
      if (index == 0) {
        _pulseRefreshTick++;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: [
          PulseHomeScreen(
            refreshTick: _pulseRefreshTick,
            onNavigateTab: _switchTab,
          ),
          const NetworkGuardScreen(),
          const AppAuditScreen(),
          const ConnectivityScreen(),
          const FileInspectorScreen(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _switchTab,
        backgroundColor: AuraTheme.backgroundDark,
        selectedItemColor: AuraTheme.neonCyan,
        unselectedItemColor: Colors.white38,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.show_chart),
            label: 'Pulso',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.alt_route),
            label: 'Red VPN',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.apps),
            label: 'Apps',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.wifi_tethering),
            label: 'Wi-Fi/TLS',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.find_in_page),
            label: 'Archivos',
          ),
        ],
      ),
    );
  }
}
