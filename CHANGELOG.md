# Changelog

Todos los cambios notables de **SpanPane** se documentan en este archivo. El formato sigue [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/) y [Semantic Versioning](https://semver.org/lang/es/).

## [1.1.4] - 2026-12-08

### Corregido
- **Solucionado el cuelgue/bloqueo total al conectar el monitor externo**: eliminado el bucle infinito de redibujado provocado por mutar estado `@Observable` dentro de `ReparentableWebView.updateUIView` y evitado que las vistas espejo en iPhone (`isInteractiveCanvas == false`) roben o reacoplen la instancia viva de `WKWebView` entre las dos pantallas.
- **Almacenamiento seguro de coordenadas WebView (`hitRegistry.setWebFrame`)**: movido el rectángulo del área web a un registro no observable dentro de `DesktopHitRegistry` y guardado idempotente en `updateDisplayDiagnostics` y `markExternalDisplayConnected`.
- **Feedback directo en Trackpad (`lastClickDiagnostic`)**: muestra exactamente qué botón del Dock/ventana o coordenada web pulsó el clic.

## [1.1.3] - 2026-12-07

### Añadido
- **Espejo interactivo 1:1 para ratón AssistiveTouch y toque directo**: nuevo componente `InteractiveDesktopMirrorView` (`moveCursorAbsolute` + `RemoteMirrorInputSurface`) integrado arriba en **Modo Trackpad** y a pantalla completa en **Controlar monitor directo (1:1)** para que cada clic/arrastre del ratón bajo *AssistiveTouch* (o del dedo) sobre la pantalla del iPhone actúe al instante en la coordenada proporcional del monitor externo (`1920×1080`).

### Corregido
- **Vista previa siempre activa en Modo Trackpad**: al conectar monitor externo, el Modo Trackpad muestra por defecto el espejo interactivo 1:1 encima del Trackpad OLED para controlar ventanas, Dock y webs directamente con AssistiveTouch o el dedo.

## [1.1.2] - 2026-12-07

### Añadido
- **Feedback visual de clic en el monitor externo**: anillo naranja animado alrededor del cursor virtual (`clickPulseID`) en cada clic del trackpad o ratón.
- **Telemetría en vivo de eventos de ratón**: contadores `Movs` y `Clics` visibles tanto en **Panel de control** como en **Soporte y diagnóstico**, más guía rápida de *AssistiveTouch* para ratones USB/BT en iPhone.

### Corregido
- **Clic directo en páginas web (`WKWebView`) sin depender de redibujado SwiftUI**: `DesktopCoordinator.dispatchClick`, `dispatchScroll` y `sendVirtualText` ahora invocan directamente a `WebViewPool.shared` usando las coordenadas exactas de `webContentFrames`.
- **Alineación exacta de la punta del puntero y registro aislado (`isInteractiveCanvas`)**: alineada la punta visual de la flecha del cursor sobre la coordenada real del clic y evitado que las vistas previas en miniatura sobrescriban los botones del monitor `1920×1080`.
- **Captura automática para ratón por cable USB / Bluetooth y puntero indirecto**: activación automática de captura al conectar monitor externo y ratón, `handlerQueue = .main` explícito en `GCMouse`, y gestos UIKit `UIPanGestureRecognizer` / `UITapGestureRecognizer` filtrados por `indirectPointer` para ratones gestionados por iOS / AssistiveTouch.
- **Tolerancia ampliada para toque de 1 dedo en Trackpad**: ampliada ventana de detección (`0,70 s` / `22 pt`) en `TrackpadSurfaceUIView`.

## [1.1.1] - 2026-12-07

### Añadido
- **Accesos directos visibles en el Panel de control (`v1.1.1`)**: botón siempre visible **"Abrir Escritorio a pantalla completa"** junto a cuadrícula rápida de **Suites y Apps (Jellyfin, Plex, IPTV)**, **Suite Office**, **Fototeca y Editor** y **Fondos de pantalla**, además de insignia de versión e interruptor directo **"Capturar ratón Bluetooth en SpanPane"**.
- **Vista previa en vivo dentro del Modo Trackpad**: miniatura del escritorio en tiempo real visible automáticamente al usar Trackpad sin monitor conectado para ver el movimiento y clic del cursor al instante.

### Corregido
- **Trackpad fluido sin tirones (60/120 Hz)**: aislada la posición del cursor en `CursorState` observable independiente y `DesktopCursorOverlayView` para que mover el cursor no re-renderice todas las ventanas ni `WKWebView`.
- **Clics funcionales con 1 dedo y ratón**: creado `DesktopHitRegistry` para enrutar clics del cursor virtual también a botones SwiftUI nativos (Dock, semáforos de ventana, pestañas del navegador, marcadores, escritorios y Cajón de Apps) y calibradas las coordenadas exactas dentro de `WKWebView` (con resolución del elemento interactivo `.closest('a,button,...')`).
- **Ratón físico Bluetooth operativo en iPhone**: añadido `CompanionHostingController` con `prefersPointerLocked`, observación de `.GCMouseDidBecomeCurrent` / `GCMouse.current` y `UIPointerLockState.didChangeNotification`, más respaldo `UIHoverGestureRecognizer` para punteros indirectos.

## [1.1.0] - 2026-12-07

### Añadido
- **Modo de salida Extender vs Duplicar**: selector directo en el Panel de control y Ajustes para elegir entre escritorio extendido sin barras negras o duplicación limpia en el monitor.
- **Fondos de pantalla personalizados**: 6 temas integrados (incluyendo Cobre Nocturno, Aurora Esmeralda y Negro OLED) más selección de cualquier foto propia desde la Fototeca con control de oscurecimiento.
- **Cajón de Apps e Instalador de Suites**: catálogo rápido en 1 toque para **Jellyfin**, **Plex**, **Emby**, **GenOffice Web**, **Artcraft Suite**, **Google Docs**, **YouTube** y **Twitch**, instalador por URL o IP local (`192.168.x.x:8096`), lanzador de apps nativas del iPhone por esquema URL, gestión de Dock y **Modo Cine** a pantalla completa sin bordes.
- **Suite Ofimática mejorada**: selector nativo de documentos desde iPhone Archivos / iCloud / GenOffice / Artcraft (`fileImporter`) + vista QuickLook + editor rápido integrado de texto, Markdown y hojas CSV.
- **Visor y Editor de Fototeca (`CoreImage`)**: galería, presentación automática, zoom, 6 filtros preset, ajustes de brillo/contraste/saturación/exposición/calidez/viñeta, rotación, volteo, recorte (`16:9`, `4:3`, `1:1`) y guardado en Archivos o Carrete del iPhone.

### Corregido
- **Trackpad + Teclado (clic con un dedo)**: reescrita la superficie táctil (`TrackpadSurfaceUIView`) con seguimiento directo de toques y zona muerta de 4 pt para eliminar la cancelación de gestos entre paneo y toque al tener el teclado virtual abierto, añadiendo feedback háptico, indicador visual de clic y botón dedicado de clic izquierdo en la barra IME.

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
