# CONTEXT.md — Memoria Técnica (AURA MOBILE DEFENS (V-1.0.0)
- Stack: Flutter / Android APK
- Rama: feat/mejora-7ofi
- Objetivo: SPRINT 2 DE 6 — CORTAFUEGOS LOCAL SIN ROOT (VpnService + DNS GUARD). Implementa android/app/src/main/kotlin/com/auramo/defense/AuraVpnService.kt usando Android VpnService local dentro del teléfono (sin servidores externos), con inspección de consultas DNS salientes, bloqueo de dominios de rastreo/malware por lista local y filtrado por app (addDisallowedApplication). Conéctalo por MethodChannel/Eve
- Archivos (20): .github/workflows/build-apk.yml, .gitignore, android/app/src/main/AndroidManifest.xml, android/app/src/main/kotlin/com/auramo/defense/AuraVpnService.kt, android/app/src/main/kotlin/com/auramo/defense/MainActivity.kt, docs/ACTA_CIERRE.md, docs/CONTEXT.md, docs/PLAN_TECNICO.md, docs/SECURITY_REPORT.md, lib/main.dart, lib/models/defense_models.dart, lib/screens/network_guard_screen.dart, lib/screens/pulse_home_screen.dart, lib/services/android_bridge.dart, lib/theme/aura_theme.dart, lib/widgets/neural_telemetry_wave.dart, pubspec.yaml, README.md, test/network_guard_test.dart, test/widget_test.dart
- Seguridad: 100/100
