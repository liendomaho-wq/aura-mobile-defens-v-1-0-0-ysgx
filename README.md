# Aura Mo — AURA Mobile Defense (V-1.0.0)

Aplicación Android de **ciberdefensa móvil 100 % sin root**, construida con **Flutter** y motores nativos en **Kotlin** (`MethodChannel` + `EventChannel`), diseñada bajo una interfaz AMOLED de alto contraste, telemetría en tiempo real y auditoría no destructiva del dispositivo.

---

## Principios de Ingeniería y Seguridad

1. **100 % Sin Root:** No ejecuta `su`, no solicita privilegios administrativos ni modifica particiones o archivos del sistema Android. Opera exclusivamente sobre APIs públicas oficiales del SDK de Android.
2. **Protección No Destructiva:** Jamás detiene procesos del sistema ni elimina archivos de forma automática. Ante cualquier anomalía, notifica al usuario, filtra tráfico DNS mediante `VpnService` local o redirige a la configuración oficial de Android.
3. **Identidad Visual Tecnológica:** Estética AMOLED (`#05070B`) con superficies translúcidas (`#0D1320`), acentos cian neón (`#00F0FF`) y violeta neuronal (`#8B5CF6`), y visualización de telemetría mediante ondas sinusoidales animadas (`CustomPainter`), sin escudos ni radares tradicionales.

---

## Módulos de Defensa (5 Pestañas)

| Módulo | Pantalla Flutter | Motor Nativo / Servicio | Capacidades Principales |
| :--- | :--- | :--- | :--- |
| **Pulso** | `pulse_home_screen.dart` | `MainActivity.kt` (`getSystemTelemetry`) | Puntuación de postura general (`0–100`), verificación pasiva de integridad del sistema, estado del túnel VPN y resumen de los 4 motores en tiempo real. |
| **Red VPN** | `network_guard_screen.dart` | `AuraVpnService.kt` (`VpnService`) | Cortafuegos DNS local sin root (`10.0.0.1/32` hacia `1.1.1.1:53`) que mantiene intacta la conectividad Wi-Fi/4G, bloquea dominios de rastreo/phishing con `NXDOMAIN` y emite telemetría por `EventChannel`. |
| **Apps** | `app_audit_screen.dart` | `AppAuditor.kt` (`PackageManager`) | Audita aplicaciones de usuario instaladas, detecta instalaciones externas (*sideloading*), servicios de accesibilidad activos y permisos sensibles (`SMS`, `CAMERA`, `RECORD_AUDIO`, ubicación en segundo plano, `SYSTEM_ALERT_WINDOW`), calcula puntaje de riesgo y abre Ajustes de la app. |
| **Wi-Fi / TLS** | `connectivity_screen.dart` | `NetworkTrustInspector.kt` | Inspecciona red activa (Wi-Fi/Celular), SSID, detección de portal cautivo, estado de DNS Privado (DoT), bloqueo de pantalla/PIN (`KeyguardManager`), depuración USB (ADB) y auditoría interactiva de certificados X.509 HTTPS/TLS. |
| **Archivos** | `file_inspector_screen.dart` | `FileAndApkInspector.kt` + `phishing_analyzer.dart` | Selección segura mediante Storage Access Framework (`ACTION_OPEN_DOCUMENT`) para cálculo de hash **SHA-256** e inspección estática de `.apk` (paquete, versión y permisos peligrosos), junto con analizador heurístico offline anti-phishing (homógrafos Punycode `xn--`, IPs directas, TLDs de riesgo, `@` en URL) e historial forense. |

---

## Estructura del Proyecto

```text
├── .github/workflows/
│   └── build-apk.yml                         # CI/CD: analyze, tests, APK release y publicación
├── android/app/src/main/
│   ├── AndroidManifest.xml                   # Permisos mínimos y declaración de AuraVpnService
│   └── kotlin/com/auramo/defense/
│       ├── MainActivity.kt                   # Puente MethodChannel & EventChannel
│       ├── AuraVpnService.kt                 # Túnel VPN local de inspección DNS
│       ├── AppAuditor.kt                     # Auditoría de paquetes, sideloading y permisos
│       ├── NetworkTrustInspector.kt          # Inspector de red, postura y TLS X.509
│       └── FileAndApkInspector.kt            # Hashing SHA-256 e inspección estática de APK
├── lib/
│   ├── main.dart                             # Navegación de 5 módulos (AuraMobileDefenseApp)
│   ├── theme/aura_theme.dart                 # Paleta AMOLED, tipografía y estilos glassmorphism
│   ├── models/defense_models.dart            # Modelos de postura, telemetría y auditoría
│   ├── widgets/neural_telemetry_wave.dart    # CustomPainter animado de telemetría neuronal
│   ├── services/
│   │   ├── android_bridge.dart               # Cliente tipado hacia Kotlin con fallback para tests
│   │   └── phishing_analyzer.dart            # Motor heurístico offline anti-phishing
│   └── screens/                              # Pantallas de los 5 módulos
├── test/                                     # 5 suites de pruebas (UI, VPN, modelos, TLS, phishing)
└── pubspec.yaml                              # Dependencias Flutter (Material 3, crypto)
```

---

## Permisos Declarados (`AndroidManifest.xml`)

- `INTERNET` / `ACCESS_NETWORK_STATE` / `ACCESS_WIFI_STATE`: verificación de conectividad, inspección de estado Wi-Fi/portal cautivo, auditoría TLS y reenvío DNS en el túnel local.
- `BIND_VPN_SERVICE` / `FOREGROUND_SERVICE`: operación oficial del servicio local `AuraVpnService` bajo consentimiento explícito del usuario (`VpnService.prepare`).
- `QUERY_ALL_PACKAGES`: requerido en Android 11+ para que el módulo **Apps** audite riesgos, permisos y origen de instalación de aplicaciones de terceros instaladas en el dispositivo.

---

## Pruebas y Compilación (CI/CD)

El proyecto utiliza **GitHub Actions** (`.github/workflows/build-apk.yml`) con **Java 17 (Temurin)**, **Flutter (`stable`)** y **`minSdk 24` (Android 7.0+)**:

```bash
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test
flutter build apk --release
```

### Suites de pruebas incluidas (`test/`)
- `widget_test.dart`: valida la integridad del shell principal de **Aura Mo**, sus 5 pestañas y la ausencia estricta de iconos de escudos.
- `network_guard_test.dart`: verifica el renderizado y controles del módulo **DNS Guard & Firewall Local**.
- `app_audit_test.dart`: valida el parseo seguro y valores por defecto de `AppAuditItem`.
- `connectivity_test.dart`: prueba los contratos y *fallbacks* de postura de red y auditoría TLS en `AndroidBridge`.
- `file_inspector_test.dart`: prueba la detección de ataques Punycode, IPs directas, TLDs de alto riesgo y URLs seguras en `PhishingAnalyzer`.

---

## Descarga e Instalación

Cada *push* aprobado en la rama `main` genera automáticamente un compilado firmado de prueba/release:
1. Ve a la pestaña **Releases** del repositorio y descarga **`app-release.apk`** (o descárgalo desde **Actions -> Artifacts -> `aura-mo-release-apk`**).
2. Abre el archivo en tu dispositivo Android (Android 7.0+ / API 24+) y acepta la instalación desde el navegador si el sistema lo solicita.

---

## Licencia y Uso

Proyecto desarrollado para auditoría defensiva, monitoreo de postura y educación en seguridad móvil Android sin privilegios root.
