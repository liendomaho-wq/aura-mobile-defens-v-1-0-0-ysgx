import 'package:flutter/material.dart';

void main() => runApp(const DevCorpApp());

class DevCorpApp extends StatelessWidget {
  const DevCorpApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AURA MOBILE DEFENS (V-1.0.0',
      theme: ThemeData.dark(useMaterial3: true),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AURA MOBILE DEFENS (V-1.0.0')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Text('Objetivo: SPRINT 1 DE 6 — ARQUITECTURA BASE Y DISEÑO DE "AURA MO" (CIBERDEFENSA ANDROID 100% SIN ROOT).

REGLAS DE INGENIERÍA Y SEGURIDAD INQUEBRANTAB'),
      ),
    );
  }
}
