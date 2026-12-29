#!/usr/bin/env python3
"""Make a Godot web export installable/offline (PWA): copies template/pwa
(manifest, service worker, icons, install/offline UI) into the export dir and
injects manifest/iOS meta + pwa.js into index.html. Idempotent.
Offline storage: engine wasm ~31 MB + scene pck are precached cache-first
after first online load. The service worker cache is stamped per parcel --
heli-pwa-<parcel-slug>-vN -- so multiple flyovers on one origin keep
separate offline caches and an update only evicts its own predecessor,
never other parcels'/apps' caches. Bump --version to ship an update.
Usage: make_pwa.py [export-dir] [--slug parcel-slug] [--version N]
Slug defaults to the export dir's parent name when the export dir is the
generic 'web-export' (e.g. my-parcel/web-export -> my-parcel)."""
import argparse, pathlib, re, shutil

def sanitize_slug(raw):
    slug = re.sub(r'[^a-z0-9]+', '-', (raw or '').lower()).strip('-')
    return slug or 'parcel'

def derive_slug(export):
    name = export.resolve().name
    if name in ('web-export', 'export', 'dist', 'build', 'public'):
        name = export.resolve().parent.name
    return sanitize_slug(name)

def make_pwa(export_dir, slug=None, version=5):
    export = pathlib.Path(export_dir)
    src = pathlib.Path(__file__).resolve().parent.parent / 'template' / 'pwa'
    slug = sanitize_slug(slug) if slug else derive_slug(export)
    for f in src.rglob('*'):
        if f.is_file():
            d = export / f.relative_to(src)
            d.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(f, d)
    sw = export / 'sw.js'
    sw.write_text(sw.read_text()
                  .replace('__PARCEL_SLUG__', slug)
                  .replace('__CACHE_VERSION__', str(int(version))))
    html = (export / 'index.html').read_text()
    if 'manifest.webmanifest' not in html:
        head = ('<link rel="manifest" href="manifest.webmanifest">'
          '<meta name="theme-color" content="#0b1220">'
          '<meta name="mobile-web-app-capable" content="yes">'
          '<meta name="apple-mobile-web-app-capable" content="yes">'
          '<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">'
          '<meta name="apple-mobile-web-app-title" content="Parcel Viewer">'
          '<link rel="apple-touch-icon" sizes="180x180" href="icons/apple-touch-icon.png">'
          '<link rel="icon" sizes="192x192" href="icons/icon-192.png" type="image/png">'
          '<link rel="icon" href="icons/icon-512.svg" type="image/svg+xml">')
        html = html.replace('</head>', head + '</head>', 1)
        html = html.replace('</body>', '<script src="touch-controls.js"></script><script src="pwa.js" data-sw="sw.js"></script></body>', 1)
        (export / 'index.html').write_text(html)
    return export

if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('export_dir', nargs='?', default='web-export')
    ap.add_argument('--slug', help='parcel slug for the cache name (default: derived from path)')
    ap.add_argument('--version', type=int, default=5, help='cache version N in heli-pwa-<slug>-vN (bump to ship an update)')
    a = ap.parse_args()
    print(make_pwa(a.export_dir, slug=a.slug, version=a.version))
