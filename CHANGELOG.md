# Changelog

Todos los cambios notables de **SpanPane** se documentan en este archivo. El formato sigue [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y [Semantic Versioning](https://semver.org/lang/es/).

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
