"""Publish the verified unsigned SpanPane IPA and SideStore manifest to OpenCloud (optional CI backend)."""

from __future__ import annotations

from base64 import b64encode
from contextlib import contextmanager
from datetime import datetime, timezone
import hashlib
from http.client import HTTPConnection, HTTPException, HTTPSConnection
import json
import os
from pathlib import Path
import plistlib
import re
import sys
from time import monotonic, sleep
from urllib.parse import quote, urlsplit
from uuid import uuid4
from zipfile import BadZipFile, ZipFile


HOST = 'drive.minisky.ovh'
APP = 'SpanPane'
BUNDLE_ID = 'com.spanpane.app'
DEVELOPER = 'Aitor Santafe'
GITHUB_PAGES_BASE = 'https://aitorsantafe.github.io/SpanPane/'
VERSION = re.compile(r'[0-9]+\.[0-9]+\.[0-9]+')
IPA_NAME = re.compile(r'SpanPane-[0-9]+\.[0-9]+\.[0-9]+(?:-[a-f0-9]{12})?\.ipa')
CATALOG_LOCK = '.sidestore-catalog.lock'
SCREENSHOT_FILES = (
    'assets/desktop-preview.png',
    'assets/dashboard.png',
    'assets/trackpad.png',
    'assets/onboarding.png',
    'assets/settings.png',
    'assets/paywall.png',
)
DEFAULT_ICON = (
    Path(__file__).resolve().parents[2]
    / 'Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png'
)

APP_PERMISSIONS = {
    'entitlements': [],
    'privacy': {
        'NSCameraUsageDescription': (
            'Necesaria para activar la cámara en videollamadas dentro del navegador en pantalla externa.'
        ),
        'NSMicrophoneUsageDescription': (
            'Necesario para usar el micrófono durante llamadas y reuniones web en pantalla externa.'
        ),
        'NSCalendarsFullAccessUsageDescription': (
            'Permite mostrar tus próximos eventos del calendario en el escritorio y en Búsqueda Inteligente.'
        ),
        'NSRemindersFullAccessUsageDescription': (
            'Permite consultar y gestionar tus recordatorios desde la app de escritorio.'
        ),
        'NSPhotoLibraryUsageDescription': (
            'Permite visualizar y editar tus fotos y vídeos a pantalla completa en el monitor o televisor externo.'
        ),
        'NSPhotoLibraryAddUsageDescription': (
            'Permite guardar copias de tus fotos editadas directamente en tu Fototeca.'
        ),
    },
}

LOCALIZED_DESCRIPTION = (
    'Convierte tu iPhone o iPad en un espacio de trabajo multi-ventana al conectarlo por USB-C, HDMI o AirPlay a cualquier monitor externo o televisor, sin barras negras ni suscripciones semanales.\n\n'
    'FUNCIONES PRINCIPALES\n'
    '• Escritorios virtuales y ventanas flotantes: mueve, redimensiona, minimiza y organiza varios escritorios independientes con rotación horizontal o vertical y ajuste anti-recorte.\n'
    '• Navegador de escritorio multi-pestaña: User-Agent desktop completo, barra de marcadores, importación HTML/CSV en Keychain local, gestor de descargas y bloqueador de anuncios y rastreadores integrado (WKContentRuleList) global y por dominio.\n'
    '• Fallback móvil en un toque: si un formulario o iframe externo bloquea clics remotos, pasa la pestaña viva al iPhone y devuélvela al monitor sin recargar.\n'
    '• Búsqueda Instantánea (⌥Space) y Cajón de Apps: fija cualquier web al Dock y encuentra apps, archivos en sandbox, cálculos matemáticos, conversiones o eventos al instante.\n'
    '• Suite local sin conexión: Explorador de archivos, visor y anotador de PDF (PDFKit), visor Office (QuickLook), Notas rápidas, Calculadora, Calendario/Recordatorios (EventKit), Fototeca y reproductor multimedia.\n'
    '• Control flexible: usa ratón, teclado y mando Bluetooth (con guía de 5 pasos de AssistiveTouch para aislar el puntero en el monitor) o convierte el iPhone en un trackpad OLED oscuro con barra IME.\n\n'
    'PRIVACIDAD REAL\n'
    '• Cero cuentas de usuario, cero servidores propios y cero telemetría de navegación.\n'
    '• Tus archivos, pestañas, marcadores y contraseñas importadas permanecen cifrados en tu dispositivo (con sincronización iCloud opcional).\n\n'
    'COMPATIBILIDAD\n'
    '• Requiere iOS 17.6+ con salida de vídeo por USB-C/adaptador HDMI o AirPlay. Por restricciones del sandbox de iOS, las ventanas ejecutan aplicaciones web en modo escritorio y las herramientas integradas de SpanPane (no apps nativas externas).'
)


class PublishError(Exception):
    """Error seguro para logs de CI sin exponer secretos."""


class OpenCloud:
    def __init__(
        self,
        config: dict,
        *,
        host: str = HOST,
        store_host: str | None = None,
        scheme: str = 'https',
    ):
        self.host = host
        self.scheme = scheme
        self.write_path = config['writePath']
        legacy_base = config['readBase']

        if not re.fullmatch(r'/remote\.php/dav/public-files/[A-Za-z0-9_-]+/', self.write_path):
            raise PublishError('Ruta de escritura de OpenCloud inválida.')
        if not re.fullmatch(
            r'https://(?:drive\.minisky\.ovh|apps\.minisky\.ovh)/sidestore/[a-f0-9]{48}/',
            legacy_base,
        ):
            raise PublishError('Ruta de lectura de SideStore inválida.')

        read_url = urlsplit(legacy_base)
        self.store_host = store_host or read_url.hostname
        self.read_path = read_url.path
        self.read_base = f'{self.scheme}://{self.store_host}{self.read_path}'
        password = config['writePassword']
        if not isinstance(password, str) or not password:
            raise PublishError('Falta la contraseña del enlace de escritura.')
        self.authorization = 'Basic ' + b64encode(('public:' + password).encode()).decode('ascii')

    def _connect(self, hostname: str) -> HTTPConnection:
        if self.scheme == 'http':
            return HTTPConnection(hostname, timeout=60)
        return HTTPSConnection(hostname, timeout=60)

    def request(self, method: str, name: str, headers: dict | None = None, body=None) -> tuple[int, bytes]:
        connection = self._connect(self.host)
        request_headers = {'Authorization': self.authorization, **(headers or {})}
        try:
            connection.request(method, self.write_path + quote(name, safe=''), body, request_headers)
            response = connection.getresponse()
            data = response.read(256 * 1024 + 1) if method == 'GET' and response.status == 200 else b''
            if len(data) > 256 * 1024:
                raise PublishError('El manifiesto existente supera el tamaño admitido.')
            return response.status, data
        finally:
            connection.close()

    def public_request(
        self,
        method: str,
        name: str,
        headers: dict | None = None,
        *,
        max_bytes: int = 64,
    ) -> tuple[int, dict[str, str], bytes]:
        connection = self._connect(self.store_host)
        try:
            connection.request(method, self.read_path + quote(name, safe=''), headers=headers or {})
            response = connection.getresponse()
            header_map = {k.lower(): v for k, v in response.getheaders()}
            return response.status, header_map, response.read(max_bytes)
        finally:
            connection.close()

    def ensure_icon(self, icon_path: Path | None) -> None:
        if not icon_path or not icon_path.is_file():
            return
        icon_bytes = icon_path.read_bytes()
        self.put('icon.png', icon_bytes, len(icon_bytes), 'image/png', overwrite=True)

    def put(self, name: str, body, size: int, content_type: str, overwrite: bool) -> bool:
        temporary = '.sp-' + uuid4().hex + '-' + name
        moved = False
        try:
            status, _ = self.request(
                'PUT',
                temporary,
                {'Content-Length': str(size), 'Content-Type': content_type},
                body,
            )
            if status not in (200, 201, 204):
                raise PublishError(f'OpenCloud rechazó la subida temporal (HTTP {status}).')

            destination = f'{self.scheme}://{self.host}{self.write_path}{quote(name, safe="")}'
            status, _ = self.request(
                'MOVE',
                temporary,
                {'Destination': destination, 'Overwrite': 'T' if overwrite else 'F'},
            )
            moved = status in (201, 204)
            if not moved and (overwrite or status != 412):
                raise PublishError(f'OpenCloud rechazó la publicación (HTTP {status}).')
            return moved
        finally:
            if not moved:
                try:
                    self.request('DELETE', temporary)
                except (OSError, HTTPException):
                    pass

    @contextmanager
    def catalog_lock(self, commit: str):
        owner = commit.encode('ascii')
        deadline = monotonic() + 60
        while not self.put(CATALOG_LOCK, owner, len(owner), 'text/plain', overwrite=False):
            if monotonic() >= deadline:
                raise PublishError('Otro build mantiene el bloqueo de publicación del catálogo.')
            sleep(3)
        try:
            yield
        finally:
            status, _ = self.request('DELETE', CATALOG_LOCK)
            if status not in (204, 404):
                raise PublishError(f'No se pudo liberar el bloqueo de publicación (HTTP {status}).')


def ipa_metadata(ipa: Path) -> dict:
    if not ipa.is_file():
        raise PublishError(f'No existe el archivo IPA esperado ({ipa.name}).')
    with ZipFile(ipa) as archive:
        names = archive.namelist()
        plists = [name for name in names if re.fullmatch(r'Payload/[^/]+\.app/Info\.plist', name)]
        if len(plists) != 1:
            raise PublishError('El IPA debe contener una única aplicación.')
        if any(re.match(r'Payload/[^/]+\.app/Watch(?:/|$)', name) for name in names):
            raise PublishError('El IPA contiene la carpeta Watch/; elimínala antes de publicar en SideStore.')
        info = plistlib.loads(archive.read(plists[0]))

    version = info.get('CFBundleShortVersionString', '')
    build = info.get('CFBundleVersion', '')
    if (
        info.get('CFBundleIdentifier') != BUNDLE_ID
        or not VERSION.fullmatch(version)
        or not re.fullmatch(r'[0-9]+', build)
    ):
        raise PublishError('Identificador o versión del IPA inesperados.')

    sha = hashlib.sha256()
    with ipa.open('rb') as binary:
        for chunk in iter(lambda: binary.read(1024 * 1024), b''):
            sha.update(chunk)

    return {
        'version': version,
        'buildVersion': build,
        'size': ipa.stat().st_size,
        'minOSVersion': info.get('MinimumOSVersion', '17.6'),
        'sha256': sha.hexdigest(),
    }


def load_release_notes(commit: str, build_version: str = '') -> str:
    tag = f'Compilación #{build_version} ({commit[:12]}).' if build_version else f'Compilación ({commit[:12]}).'
    changelog = Path(__file__).resolve().parents[2] / 'CHANGELOG.md'
    if not changelog.is_file():
        return tag

    lines = changelog.read_text(encoding='utf-8').splitlines()
    bullets = []
    in_latest = False
    for raw in lines:
        stripped = raw.strip()
        if stripped.startswith('## ['):
            if in_latest:
                break
            in_latest = True
            continue
        if in_latest and stripped.startswith('- '):
            clean = stripped[2:].replace('**', '').replace('`', '').strip()
            if clean:
                bullets.append(f'• {clean}')

    if not bullets:
        return tag
    summary = '\n'.join(bullets[:8])
    return f'{summary}\n\n{tag}'


def build_source_manifest(
    *,
    icon_url: str,
    screenshot_base_url: str,
    versions: list[dict],
    existing_app: dict | None = None,
) -> dict:
    entry = versions[0]
    screenshots = [
        {'imageURL': screenshot_base_url + rel, 'width': 1206, 'height': 2622}
        for rel in SCREENSHOT_FILES
    ]
    listing = {
        **(existing_app or {}),
        'name': APP,
        'bundleIdentifier': BUNDLE_ID,
        'developerName': DEVELOPER,
        'subtitle': 'Ventanas reales en tu monitor externo',
        'localizedDescription': LOCALIZED_DESCRIPTION,
        'iconURL': icon_url,
        'tintColor': '#FF9F5A',
        'category': 'productivity',
        'screenshotURLs': [screenshot_base_url + rel for rel in SCREENSHOT_FILES],
        'screenshots': {
            'iphone': screenshots,
        },
        'appPermissions': APP_PERMISSIONS,
        'version': entry['version'],
        'versionDate': entry['date'],
        'downloadURL': entry['downloadURL'],
        'versionDescription': entry.get('localizedDescription', ''),
        'size': entry['size'],
        'versions': versions,
    }
    return {
        'name': 'SpanPane · Fuente Oficial',
        'identifier': BUNDLE_ID + '.sidestore',
        'subtitle': 'Escritorio multi-ventana para iPhone y iPad',
        'description': (
            'Fuente oficial de SideStore para SpanPane, desarrollada por Aitor Santafe. '
            'Incluye firmas de compilación verificadas, historial de versiones, permisos transparentes y capturas de pantalla.'
        ),
        'iconURL': icon_url,
        'website': GITHUB_PAGES_BASE,
        'tintColor': '#FF9F5A',
        'featuredApps': [BUNDLE_ID],
        'apps': [listing],
        'news': [
            {
                'title': 'Lanzamiento SpanPane 1.0.0',
                'identifier': 'spanpane-1-0-0-launch',
                'caption': 'Escritorios virtuales por USB-C o AirPlay, visor PDF/Office, Smart Search y privacidad 100 % local.',
                'date': entry['date'],
                'tintColor': '#FF9F5A',
                'imageURL': screenshot_base_url + 'assets/og-card.png',
                'appID': BUNDLE_ID,
                'notify': False,
            }
        ],
    }


def main() -> int:
    try:
        args = sys.argv[1:]
        if '--write-pages' in args:
            args.remove('--write-pages')
            if len(args) < 3:
                raise PublishError(
                    'Uso: publish-sidestore.py --write-pages <ruta-al-ipa> <download-url> <commit-sha> [output-json]'
                )
            ipa = Path(args[0])
            download_url = args[1]
            commit = args[2]
            output = Path(args[3]) if len(args) >= 4 else Path(__file__).resolve().parents[2] / 'docs/apps.json'
            entry = ipa_metadata(ipa)
            entry['date'] = datetime.now(timezone.utc).isoformat(timespec='seconds')
            entry['downloadURL'] = download_url
            entry['localizedDescription'] = load_release_notes(commit, str(entry['buildVersion']))
            manifest = build_source_manifest(
                icon_url=GITHUB_PAGES_BASE + 'icon.png',
                screenshot_base_url=GITHUB_PAGES_BASE,
                versions=[entry],
            )
            output.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
            print(f'Manifiesto SideStore generado en {output} (size={entry["size"]}, sha256={entry["sha256"]})')
            return 0

        if len(args) < 1:
            raise PublishError('Uso: publish-sidestore.py <ruta-al-ipa> [ruta-al-icono]')
        config = json.loads(os.environ['SIDESTORE_OPEN_CLOUD_CONFIG'])
        cloud = OpenCloud(config)
        ipa = Path(args[0])
        commit = os.environ['CM_COMMIT']
        icon_arg = Path(args[1]) if len(args) >= 2 else DEFAULT_ICON
        entry = ipa_metadata(ipa)
        name = f'SpanPane-{entry["version"]}-{commit[:12]}.ipa'
        cloud.ensure_icon(icon_arg)
        with ipa.open('rb') as binary:
            cloud.put(name, binary, entry['size'], 'application/octet-stream', overwrite=False)
        entry['date'] = datetime.now(timezone.utc).isoformat(timespec='seconds')
        entry['downloadURL'] = cloud.read_base + name
        entry['localizedDescription'] = load_release_notes(commit, str(entry['buildVersion']))
        manifest = build_source_manifest(
            icon_url=cloud.read_base + 'icon.png',
            screenshot_base_url=GITHUB_PAGES_BASE,
            versions=[entry],
        )
        payload = (json.dumps(manifest, ensure_ascii=False, indent=2) + '\n').encode('utf-8')
        cloud.put('apps.json', payload, len(payload), 'application/json', overwrite=True)
        print(f'IPA {name} publicado en OpenCloud.')
        return 0
    except PublishError as error:
        print(str(error), file=sys.stderr)
        return 1
    except (OSError, HTTPException, BadZipFile, ValueError, KeyError, plistlib.InvalidFileException) as error:
        print(f'Error al publicar manifiesto SideStore: {error}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
