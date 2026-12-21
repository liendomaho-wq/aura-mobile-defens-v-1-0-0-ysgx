# Aura Mo — AURA Mobile Defense (V-2.1.0)

Aplicación Android de **ciberdefensa móvil 100 % sin root**, construida con **Flutter** y motores nativos en **Kotlin** (`MethodChannel` + `EventChannel`), diseñada bajo una interfaz AMOLED de alto contraste, telemetría en tiempo real y auditoría no destructiva del dispositivo.

---

## Principios de Ingeniería y Seguridad

1. **100 % Sin Root:** No ejecuta `su`, no solicita privilegios administrativos ni modifica particiones o archivos del sistema Android. Opera exclusivamente sobre APIs públicas oficiales del SDK de Android.
2. **Protección No Destructiva:** Jamás detiene procesos del sistema ni elimina archivos de forma automática. Ante cualquier anomalía, notifica al usuario, filtra tráfico DNS mediante `VpnService` local o redirige a la configuración oficial de Android.
3. **Identidad Visual Tecnológica:** Estética AMOLED (`#05070B`) con superficies translúcidas (`#0D1320`), acentos cian neón (`#00F0FF`) y violeta neuronal (`#8B5CF6`), ondas sinusoidales animadas (`CustomPainter`) e ícono geométrico propio de prisma neón, sin escudos ni radares.
4. **Datos honestos:** Si el canal nativo falla, la UI muestra un estado no disponible en español. No se inventan puntuaciones, certificados TLS ni el cifrado Wi-Fi.

---

## Módulos de Defensa (5 Pestañas)

| Módulo | Pantalla Flutter | Motor Nativo / Servicio | Capacidades Principales |
| :--- | :--- | :--- | :--- |
| **Pulso** | `pulse_home_screen.dart` | `MainActivity.kt` (`getSystemTelemetry`) | Postura compuesta (`0–100`) leída del dispositivo, parche de seguridad Android, checklist de hallazgos y exportación JSON. Si el motor nativo no responde, se muestra **N/D**. |
| **Red VPN** | `network_guard_screen.dart` | `AuraVpnService.kt` (`VpnService` en primer plano) | Cortafuegos DNS local IPv4/IPv6, UDP y TCP, respuestas `SERVFAIL` si el upstream falla, notificación persistente, estado real de la interfaz TUN, reglas personalizadas y feed DNS en vivo. |
| **Apps** | `app_audit_screen.dart` | `AppAuditor.kt` (`PackageManager`) | Auditoría de apps de terceros: origen, firma SHA-256, `targetSdk`, accesibilidad, Device Admin y permisos sensibles distinguiendo **concedido** vs **declarado**. |
| **Wi-Fi / TLS** | `connectivity_screen.dart` | `NetworkTrustInspector.kt` | Inspector de la red física aunque la VPN local esté activa, SSID real cuando hay permiso, tipo de cifrado Open / WEP / WPA2 / WPA3 / Desconocido, proxy, portal cautivo y auditor TLS/HTTPS con huella SHA-256 X.509. |
| **Archivos** | `file_inspector_screen.dart` | `FileAndApkInspector.kt` + `phishing_analyzer.dart` | Selección SAF, hashes **SHA-256 + MD5**, análisis estático de `.apk` y analizador anti-phishing offline. |

---

## Permisos Android

- `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE`
- `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` y `NEARBY_WIFI_DEVICES` (Android 13+) para leer SSID y cifrado reales
- `FOREGROUND_SERVICE` + `FOREGROUND_SERVICE_SPECIAL_USE` para el filtro DNS persistente
- `POST_NOTIFICATIONS` para la notificación del servicio en primer plano
- `QUERY_ALL_PACKAGES` para la auditoría local de apps de usuario

Si el usuario deniega ubicación / Wi-Fi cercano, la pantalla Wi-Fi/TLS lo indica en español y no fabrica un SSID ni un cifrado “protegido”.

---

## Compilación local

Requisitos: Flutter stable 3.47 o posterior (Material UI en `package:material_ui`), JDK 17, Android SDK (`minSdk 24`).

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
flutter build apk --release
```

La versión única del proyecto vive en `pubspec.yaml` (`version: 2.1.0+3`) y Gradle la toma de Flutter.

---

## Firma de release (GitHub Secrets)

No se incluye ningún keystore ni contraseña en el repositorio. Para firmar el APK de release, configura estos secretos en GitHub:

| Secreto | Uso |
| :--- | :--- |
| `KEYSTORE_BASE64` | Keystore de release codificado en Base64 |
| `KEYSTORE_PASSWORD` | Contraseña del almacén |
| `KEY_ALIAS` | Alias de la clave |
| `KEY_PASSWORD` | Contraseña de la clave |

El workflow `.github/workflows/build-apk.yml` decodifica el keystore solo en CI. Si los secretos no están presentes, `assembleRelease` firma con la clave debug para no romper la compilación, y el APK no queda listo para distribución.

Generar el Base64 del keystore (fuera del repo):

```bash
base64 -w 0 release.keystore > keystore.b64
```

---

## Pruebas y CI

El workflow ejecuta:

- `flutter pub get`
- `flutter analyze`
- `flutter test` (fallbacks eliminados, blocklist DNS, parseo Wi-Fi y auditoría de permisos)
- `flutter build apk --release`
- Publicación de artifact y GitHub Release en `main` con la versión de `pubspec.yaml`
