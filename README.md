# Aura Mo — AURA Mobile Defense (V-2.0.0)

Aplicación Android de **ciberdefensa móvil 100 % sin root**, construida con **Flutter** y motores nativos en **Kotlin** (`MethodChannel` + `EventChannel`), diseñada bajo una interfaz AMOLED de alto contraste, telemetría en tiempo real y auditoría no destructiva del dispositivo.

---

## Principios de Ingeniería y Seguridad

1. **100 % Sin Root:** No ejecuta `su`, no solicita privilegios administrativos ni modifica particiones o archivos del sistema Android. Opera exclusivamente sobre APIs públicas oficiales del SDK de Android.
2. **Protección No Destructiva:** Jamás detiene procesos del sistema ni elimina archivos de forma automática. Ante cualquier anomalía, notifica al usuario, filtra tráfico DNS mediante `VpnService` local o redirige a la configuración oficial de Android.
3. **Identidad Visual Tecnológica:** Estética AMOLED (`#05070B`) con superficies translúcidas (`#0D1320`), acentos cian neón (`#00F0FF`) y violeta neuronal (`#8B5CF6`), ondas sinusoidales animadas (`CustomPainter`) e ícono geométrico propio de prisma neón, sin escudos ni radares.

---

## Módulos de Defensa (5 Pestañas)

| Módulo | Pantalla Flutter | Motor Nativo / Servicio | Capacidades Principales |
| :--- | :--- | :--- | :--- |
| **Pulso** | `pulse_home_screen.dart` | `MainActivity.kt` (`getSystemTelemetry`) | Postura compuesta (`0–100`) en tiempo real, parche de seguridad Android, checklist interactivo de hallazgos (bloqueo, ADB, DNS, proxy/portal), accesos directos a cada módulo y exportación JSON. |
| **Red VPN** | `network_guard_screen.dart` | `AuraVpnService.kt` (`VpnService`) | Cortafuegos DNS local sin root (`10.0.0.1/32`) hacia `1.1.1.1`, `1.1.1.2` (Anti-Malware) o `9.9.9.9` (Quad9), >60 dominios de rastreo/phishing/cryptojacking integrados, reglas personalizadas (bloqueo y lista blanca persistentes) y feed DNS en vivo por `EventChannel`. |
| **Apps** | `app_audit_screen.dart` | `AppAuditor.kt` (`PackageManager`) | Auditoría de aplicaciones de terceros: búsqueda por nombre/paquete, origen (`Play Store` vs *sideloading*), firma SHA-256, `targetSdk`, accesibilidad, Device Admin, permisos sensibles y modal de detalle con desglose de riesgo y acceso a Ajustes. |
| **Wi-Fi / TLS** | `connectivity_screen.dart` | `NetworkTrustInspector.kt` | Inspector de red Wi-Fi/Celular, SSID, banda (`2.4/5 GHz`) y velocidad, IP local, Gateway, servidores DNS, detección de Proxy HTTP silencioso y portal cautivo, postura de seguridad con accesos directos a Ajustes de Android y auditor TLS/HTTPS con *Cipher Suite* y huella SHA-256 X.509. |
| **Archivos** | `file_inspector_screen.dart` | `FileAndApkInspector.kt` + `phishing_analyzer.dart` | Selección segura SAF (`ACTION_OPEN_DOCUMENT`) con nombre/tamaño reales, hashes **SHA-256 + MD5**, análisis estático completo de `.apk` (etiqueta, SDK min/target, `FLAG_DEBUGGABLE`, firma SHA-256, permisos peligrosos y riesgo `0–100`), analizador anti-phishing offline e historial forense persistente exportable a JSON. |

---

## Pruebas y Compilación (CI/CD)

El workflow `.github/workflows/build-apk.yml` ejecuta automáticamente en cada `push` a `main`:
- `flutter pub get`
- `flutter analyze --no-fatal-infos --no-fatal-warnings`
- `flutter test` (5 suites completas)
- `flutter build apk --release` (con ícono adaptativo propio de **Aura Mo**)
- Publicación automática en **GitHub Releases** y **Artifacts**.
