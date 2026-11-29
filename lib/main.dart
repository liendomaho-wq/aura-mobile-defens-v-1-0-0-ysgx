import 'package:flutter/material.dart';
import 'theme/aura_theme.dart';
import 'screens/pulse_home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AuraMobileDefenseApp());
}

class AuraMobileDefenseApp extends StatelessWidget {
  const AuraMobileDefenseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Aura Mo Defense',
      debugShowCheckedModeBanner: false,
      theme: AuraTheme.darkTheme,
      home: const MainShell(),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const PulseHomeScreen(),
    const _PlaceholderScreen(title: 'Filtro VPN Local', icon: Icons.alt_route),
    const _PlaceholderScreen(title: 'Auditoría Apps', icon: Icons.apps),
    const _PlaceholderScreen(title: 'Seguridad Wi-Fi', icon: Icons.wifi_tethering),
    const _PlaceholderScreen(title: 'Integridad Archivos', icon: Icons.find_in_page),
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
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.show_chart), label: 'Pulso'),
          BottomNavigationBarItem(icon: Icon(Icons.alt_route), label: 'VPN Red'),
          BottomNavigationBarItem(icon: Icon(Icons.apps), label: 'Apps'),
          BottomNavigationBarItem(icon: Icon(Icons.wifi_tethering), label: 'Wi-Fi'),
          BottomNavigationBarItem(icon: Icon(Icons.find_in_page), label: 'Archivos'),
        ],
      ),
    );
  }
}

class _PlaceholderScreen extends StatelessWidget {
  final String title;
  final IconData icon;
  const _PlaceholderScreen({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AuraTheme.amoledBlack,
      appBar: AppBar(
        backgroundColor: AuraTheme.amoledBlack,
        title: Text(title, style: const TextStyle(color: AuraTheme.textWhite)),
        elevation: 0,
      ),
      body: Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: AuraTheme.glassDecoration,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: AuraTheme.cyanNeon),
              const SizedBox(height: 16),
              Text(title, style: const TextStyle(color: AuraTheme.textWhite, fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('Módulo preparado para Sprint de activación', style: TextStyle(color: AuraTheme.textMuted)),
            ],
          ),
        ),
      ),
    );
  } // No shield/radar icons used
}
