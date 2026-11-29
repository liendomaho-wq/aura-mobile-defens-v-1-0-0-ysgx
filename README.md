# AURA MOBILE DEFENS (V-1.0.0

> Generado y versionado en el workspace aislado de **DevCorp IA** (`aura-mobile-defens-v-1-0-0-ysgx`).

## Objetivo del Proyecto
SPRINT 1 DE 6 — ARQUITECTURA BASE Y DISEÑO DE "AURA MO" (CIBERDEFENSA ANDROID 100% SIN ROOT).

REGLAS DE INGENIERÍA Y SEGURIDAD INQUEBRANTABLES:
1. 100% SIN ROOT: prohibido usar su, comandos privilegiados o modificar archivos del sistema Android. Todas las funciones usarán exclusivamente APIs públicas oficiales de Android vía Kotlin MethodChannel / EventChannel.
2. SEGURIDAD DEL DISPOSITIVO: jamás cerrar procesos del sistema ni borrar archivos automáticamente; toda acción sospechosa solo alerta, bloquea tráfico vía VpnService local o guía al usuario a Ajustes de Android.
3. IDENTIDAD VISUAL ESTRICTA: PROHIBIDO dibujar o usar iconos de escudos (Icons.shield, security, verified_user con forma de escudo) y PROHIBIDO usar radares circulares o círculos concéntricos tipo sonar.
4. ESTÉTICA DE "AURA MO": interfaz completamente nueva, tecnológica y moderna: fondo AMOLED (#05070B), tarjetas de vidrio translúcido (#0D1320 al 80%), acentos cian neón (#00F0FF) y violeta neuronal (#8B5CF6), ondas sinusoidales animadas en CustomPainter representando el pulso de red/telemetría y navegación inferior de 5 módulos.

ENTREGABLES REALES DE ESTE SPRINT 1:
- pubspec.yaml con dependencias limpias de Material 3 y crypto.
- lib/theme/aura_theme.dart (paleta AMOLED, tipografía limpia y estilos glassmorphism).
- lib/widgets/neural_telemetry_wave.dart (CustomPainter animado de ondas neuronales y nodos de flujo sin escudos ni radares).
- lib/services/android_bridge.dart (MethodChannel "com.auramo.defense/native" tipado con fallback seguro para pruebas).
- lib/models/defense_models.dart (modelos de estado de postura, eventos de red, auditoría de apps, Wi-Fi e integridad).
- lib/screens/pulse_home_screen.dart (Centro de Pulso Aura Mo con puntuación de postura 0-100 y resumen de los 4 motores).
- lib/main.dart (shell completo con 5 pestañas: Pulso, Red VPN, Apps, Wi-Fi/TLS, Archivos).
- android/app/src/main/AndroidManifest.xml y android/app/src/main/kotlin/com/auramo/defense/MainActivity.kt con el canal base MethodChannel registrado.
- test/widget_test.dart verificando la app Aura Mo y que no existan referencias a escudos/radares.

## Flujo de Trabajo y Seguridad
- Rama principal protegida: `main` (solo se actualiza tras aprobación del CEO).
- Rama activa de trabajo: `feat/inicial`.
- Incluye workflow CI/CD en `.github/workflows/`.

## Compilar APK descargable
Al subir este repositorio a GitHub, el workflow `.github/workflows/build-apk.yml` compila `app-release.apk` y lo publica en **GitHub Releases** para descarga directa en tu teléfono.
