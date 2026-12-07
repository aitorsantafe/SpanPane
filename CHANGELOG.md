# Changelog

Todos los cambios notables de **SpanPane** se documentan en este archivo. El formato sigue [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y [Semantic Versioning](https://semver.org/lang/es/).

## [1.0.2] - 2026-12-07

### Corregido
- **Compatibilidad iOS 27+ con `UISceneAccessory`**: registrado `UISceneAccessory.externalNonInteractive(sceneConfiguration:)` en el controlador raíz mediante `registerSceneAccessory(_:)` (API introducida en iOS 27.0) para habilitar la entrega del monitor HDMI/USB-C al `ExternalDisplaySceneDelegate` en iPhone/iPad con iOS 27.3+.

## [1.0.1] - 2026-12-07

### Añadido / Cambiado
- **Todas las funciones Pro activadas temporalmente**: habilitado `FeatureFlags.unlockAllProTemporarily = true` para desbloquear sin restricciones toda la experiencia completa hasta nuevo aviso.
- **Rebaja del 50 % en ambos planes**: Plan Anual pasa de `14,99 €/año` a **`7,49 €/año`** y Licencia Permanente pasa de `24,99 €` a **`12,49 €`** en `Products.storekit` y `StoreKitBillingService`.

### Corregido
- **Detección HDMI / Adaptadores USB-C y Modo Espejo**: añadido soporte dual para roles de escena `UIWindowSceneSessionRoleExternalDisplayNonInteractive` y `UIWindowSceneSessionRoleExternalDisplay`, además de respaldo automático vía `UIScreen.screens` / `UIScreen.didConnectNotification` para sacar el adaptador HDMI del modo espejo y mostrar el escritorio a pantalla completa en el monitor.
- **Reconciliación automática y diagnóstico en vivo**: re-escaneo automático al activar la app o conectar cables con retraso de handshake, botón manual *Buscar monitor HDMI / AirPlay* en el panel y telemetría de `UIWindowScene` / `UIScreen` visible en **Soporte y diagnóstico**.

## [1.0.0] - 2026-12-07

### Añadido
- **Escritorios virtuales y gestor de ventanas (`UIWindowScene`)**: soporte para pantallas externas por USB-C / HDMI y modo inalámbrico AirPlay con escritorios múltiples, rotación vertical/horizontal y márgenes anti-recorte.
- **Navegador de escritorio multi-pestaña (`WebKit`)**: User-Agent de escritorio completo, barra de marcadores, importación de marcadores HTML y contraseñas CSV en Keychain local, gestor de descargas con popover y bloqueador de anuncios/rastreadores (`WKContentRuleList`) global y por dominio.
- **Fallback móvil instantáneo**: reparenting de la pestaña activa hacia el iPhone sin recarga para formularios o `<iframe>` que bloquean interacción remota.
- **Entrada híbrida y guía AssistiveTouch**: trackpad OLED oscuro con gestos multitáctiles y barra IME, soporte para ratón/teclado/mando Bluetooth (`GCMouse`, `GCKeyboard`, `GCController`) y guía paso a paso de 5 pasos de AssistiveTouch para aislar el puntero en el monitor.
- **Búsqueda Instantánea (`⌥Space`) y Cajón de Apps**: fijado de aplicaciones web en el Dock, cálculo rápido de expresiones, conversiones y búsqueda unificada de archivos y eventos.
- **Suite local integrada**: Gestor de archivos en sandbox, visor y anotador PDF (`PDFKit`), visor Office (`QuickLook`), Notas rápidas, Calculadora, Calendario y Recordatorios (`EventKit`), Fototeca (`PhotosUI`) y reproductor multimedia (`AVKit`).
- **Privacidad, diagnóstico y monetización StoreKit 2**: persistencia SQLite local con sincronización iCloud opcional (`NSUbiquitousKeyValueStore`), pantalla de diagnóstico de hardware en Soporte, prueba gratuita de 7 días, suscripción anual (14,99 €/año) y licencia permanente (24,99 €).
- **Empaquetado y distribución SideStore**: catálogo de iconos `Assets.xcassets` (`1024×1024`), manifiesto `apps.json` con permisos detallados, historial de versiones y capturas oficiales.
