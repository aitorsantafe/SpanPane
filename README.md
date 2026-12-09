<div align="center">

<img src="docs/assets/og-card.png" alt="SpanPane — Tu pantalla grande, desde tu bolsillo" width="880" />

<br/><br/>

[![Release](https://img.shields.io/github/v/release/aitorsantafe/SpanPane?style=for-the-badge&color=FF9F5A&logo=apple&logoColor=white)](https://github.com/aitorsantafe/SpanPane/releases)
[![iOS 17.6+](https://img.shields.io/badge/iOS%20%2F%20iPadOS-17.6%2B-0B0F17?style=for-the-badge&logo=apple&logoColor=FF9F5A)](https://developer.apple.com/ios/)
[![Swift 6](https://img.shields.io/badge/Swift-6.0%20Strict%20Concurrency-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![SideStore](https://img.shields.io/badge/SideStore-Fuente%20Oficial-FF9F5A?style=for-the-badge&logo=appstore&logoColor=0B0F17)](https://aitorsantafe.github.io/SpanPane/)
[![License: MIT](https://img.shields.io/badge/License-MIT-212836?style=for-the-badge)](LICENSE)

<h3>Convierte tu iPhone o iPad en un escritorio multi-ventana real en cualquier monitor USB-C, HDMI o AirPlay, sin barras negras ni suscripciones semanales.</h3>

[🌐 Web Oficial](https://aitorsantafe.github.io/SpanPane/) ·
[📦 Añadir a SideStore](https://aitorsantafe.github.io/SpanPane/#sidestore) ·
[🚀 Releases IPA](https://github.com/aitorsantafe/SpanPane/releases) ·
[🔒 Privacidad](https://aitorsantafe.github.io/SpanPane/privacy.html) ·
[🛠️ Soporte](https://aitorsantafe.github.io/SpanPane/support.html)

</div>

---

> **English.** A multiwindow desktop for iPhone and iPad on external displays through USB-C, HDMI, or AirPlay.

## Índice / Table of Contents

- [Capturas de pantalla](#capturas-de-pantalla)
- [Funciones principales](#funciones-principales)
- [Instalación rápida en SideStore](#instalación-rápida-en-sidestore)
- [Permisos y privacidad (100 % Local-First)](#permisos-y-privacidad-100--local-first)
- [Compilación local con XcodeGen](#compilación-local-con-xcodegen)
- [Estructura del proyecto](#estructura-del-proyecto)
- [Licencia](#licencia)

## Capturas de pantalla

<table>
  <tr>
    <td align="center" width="33%">
      <img src="docs/assets/desktop-preview.png" alt="Escritorio multi-ventana y navegador desktop" width="240" /><br/>
      <strong>Escritorio Multi-Ventana</strong><br/>
      <sub>Ventanas flotantes, Dock, widgets y navegador desktop</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/assets/dashboard.png" alt="Panel acompañante y controles rápidos" width="240" /><br/>
      <strong>Panel de Control en iPhone</strong><br/>
      <sub>Estado USB-C/AirPlay, periféricos y accesos rápidos</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/assets/trackpad.png" alt="Trackpad OLED oscuro con barra IME" width="240" /><br/>
      <strong>Trackpad OLED + IME</strong><br/>
      <sub>Gestos de 1, 2 y 3 dedos y teclado integrado</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33%">
      <img src="docs/assets/onboarding.png" alt="Catálogo completo de capacidades" width="240" /><br/>
      <strong>Catálogo de Funciones</strong><br/>
      <sub>Vista guiada de capacidades y flujo inicial</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/assets/assistivetouch.png" alt="Guía AssistiveTouch paso a paso" width="240" /><br/>
      <strong>Guía AssistiveTouch</strong><br/>
      <sub>5 pasos claros para aislar el ratón Bluetooth</sub>
    </td>
    <td align="center" width="33%">
      <img src="docs/assets/settings.png" alt="Ajustes completos y privacidad" width="240" /><br/>
      <strong>Ajustes y Privacidad</strong><br/>
      <sub>Apariencia, bloqueador WebKit, Keychain e iCloud</sub>
    </td>
  </tr>
</table>

---

## Funciones principales

| Área | Capacidad | Implementación |
| :--- | :--- | :--- |
| **🖥️ Pantalla externa** | Detección automática USB-C / HDMI y modo inalámbrico AirPlay con escritorios múltiples, rotación horizontal/vertical y márgenes anti-recorte. | `UIWindowScene` + `ExternalDisplaySceneDelegate` |
| **🪟 Gestor de ventanas** | Ventanas flotantes redimensionables, enfoque, minimizar, maximizar, barra superior de acciones y barra **Dock** con **Cajón de Apps**. | `DesktopCoordinator` + `SQLite` |
| **🌐 Navegador Desktop** | Múltiples pestañas con User-Agent de escritorio, zoom, búsqueda en página, modo lectura, barra de marcadores e importador HTML/CSV (Safari, Chrome, Firefox, Edge). | `WKWebView` + `KeychainVaultService` |
| **📱 Fallback móvil** | Paso temporal instantáneo de la pestaña viva hacia el iPhone para resolver `<iframe>` o botones web que bloquean entrada remota, sin recargar. | `MobileFallbackSheet` (reparenting vivo) |
| **🛡️ Bloqueador WebKit** | Reglas nativas `WKContentRuleList` globales y lista de exclusión por dominio, más gestor local de descargas. | `AdBlockRuleService` + `WKDownloadDelegate` |
| **🔍 Smart Search (`⌥Space`)** | Buscador universal de apps fijadas, archivos en sandbox, calculadora instantánea, conversiones de unidades y eventos de calendario. | `SmartSearchOverlayView` + `SmartEvaluator` |
| **📄 Suite local offline** | Explorador de archivos, visor/anotador PDF, visor Office, Notas rápidas, Calculadora, Calendario/Recordatorios, Fototeca y reproductor multimedia. | `PDFKit` · `QuickLook` · `EventKit` · `PhotosUI` · `AVKit` |
| **🎮 Control híbrido** | Trackpad oscuro OLED con gestos, barra IME CJK/español y soporte para ratón, teclado (`⌥Space`) y mando Bluetooth (*Cloud Gaming*). | `GCMouse` · `GCKeyboard` · `GCController` |
| **💳 Precios sin rodeos** | Acceso **Pro desbloqueado temporalmente**, prueba gratuita de 7 días (`0 €`), suscripción anual al 50 % (`7,49 €/año`) o licencia permanente al 50 % (`12,49 €`). | `StoreKit 2` (`Products.storekit`) |

---

## Instalación rápida en SideStore

La app está empaquetada como fuente oficial para **SideStore / AltStore** con icono de aplicación `1024×1024`, capturas reales, verificación SHA-256 del binario `.ipa` y transparencia total de permisos.

1. Abre **SideStore** en tu iPhone o iPad.
2. Ve a **Sources** → botón **+** e introduce la URL de la fuente oficial:

```text
https://aitorsantafe.github.io/SpanPane/apps.json
```

3. También puedes añadirla directamente pulsando **[Añadir fuente a SideStore](https://aitorsantafe.github.io/SpanPane/#sidestore)** o descargar el `.ipa` sin firma desde [**GitHub Releases**](https://github.com/aitorsantafe/SpanPane/releases).

---

## Permisos y privacidad (`100 % Local-First`)

SpanPane no requiere cuentas de usuario ni servidores propios. Todas tus pestañas, archivos, descargas y preferencias viven en una base SQLite local dentro del sandbox de iOS, y las credenciales importadas se cifran en el **Keychain** del dispositivo (con sincronización opcional en tu cuenta privada de iCloud mediante `NSUbiquitousKeyValueStore`).

| Permiso iOS (`Info.plist`) | Cuándo se solicita | Finalidad exacta |
| :--- | :--- | :--- |
| `NSCameraUsageDescription` | Solo al iniciar videollamadas web | Activar la cámara en reuniones y llamadas dentro del navegador desktop. |
| `NSMicrophoneUsageDescription` | Solo al usar audio en llamadas web | Enviar audio del micrófono en reuniones y llamadas desde el monitor externo. |
| `NSCalendarsFullAccessUsageDescription` | Al abrir Calendario o Smart Search | Mostrar tus próximos eventos en el escritorio y en `⌥Space`. |
| `NSRemindersFullAccessUsageDescription` | Al abrir Recordatorios | Consultar y gestionar recordatorios locales desde la app integrada. |
| `NSPhotoLibraryUsageDescription` | Al abrir Fototeca o visor multimedia | Mostrar tus fotos y vídeos a pantalla completa en el televisor o monitor. |

---

## Compilación local con XcodeGen

El proyecto utiliza **Swift 6** con concurrencia estricta (`SWIFT_STRICT_CONCURRENCY: complete`), sin dependencias externas de terceros y generación determinista con [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
# 1. Instalar XcodeGen si no está disponible
brew install xcodegen

# 2. Generar ExternalDesk.xcodeproj
xcodegen generate

# 3. Ejecutar tests unitarios y de interfaz (requiere simulador iOS 17.6+)
xcodebuild test \
  -project ExternalDesk.xcodeproj \
  -scheme ExternalDesk \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro'

# 4. Empaquetar el IPA sin firma para SideStore
bash scripts/ci/mac-build-ipa.sh .
```

### Estructura del proyecto

```text
├── project.yml                  # Manifiesto XcodeGen (Swift 6, iOS 17.6+, multi-escena)
├── Sources/
│   ├── App/                     # Delegates UIWindowScene (iPhone + pantalla externa) e input HID
│   ├── Core/
│   │   ├── Models/              # Modelos Sendable (escritorios, ventanas, pestañas, marcadores)
│   │   ├── Persistence/         # Repositorio SQLite local + migraciones
│   │   └── Services/            # AdBlock, Billing StoreKit 2, Keychain, Importador, EventKit, iCloud
│   ├── DesignSystem/            # Tokens semánticos (#FF9F5A sobre #0B0F17) y primitivas
│   └── Features/
│       ├── Companion/           # Onboarding, Dashboard, Trackpad, Fallback móvil, Ajustes, Paywall
│       └── ExternalDisplay/     # Escritorio virtual, Dock, Cajón de Apps, Smart Search, Suite offline
├── Resources/
│   ├── Assets.xcassets/         # AppIcon 1024×1024 opaco + AccentColor (#FF9F5A)
│   ├── PrivacyInfo.xcprivacy    # Manifiesto oficial de privacidad de APIs Apple
│   └── Products.storekit        # Catálogo StoreKit 2 (Prueba 7 días, Anual, Permanente)
├── Tests/ & UITests/            # Suite Swift Testing + XCUITest end-to-end
├── docs/                        # GitHub Pages + Manifiesto SideStore (apps.json) + capturas
└── scripts/ci/                  # Automatización de compilación IPA sin firma y publicación SideStore
```

---

## Licencia

Distribuido bajo licencia [MIT](LICENSE). Consulta también el historial de cambios en [CHANGELOG.md](CHANGELOG.md).
