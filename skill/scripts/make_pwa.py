#!/usr/bin/env python3
"""Make a Godot web export installable/offline (PWA): copies template/pwa
(manifest, service worker, icons, install/offline UI) into the export dir and
injects manifest/iOS meta + pwa.js into index.html. Idempotent.
Offline storage: engine wasm ~31 MB + scene pck are precached cache-first
after first online load; bump VERSION in sw.js to ship an update."""
import pathlib, shutil, sys
def make_pwa(export_dir):
    export=pathlib.Path(export_dir); src=pathlib.Path(__file__).resolve().parent.parent/'template'/'pwa'
    for f in src.rglob('*'):
        if f.is_file():
            d=export/f.relative_to(src); d.parent.mkdir(parents=True,exist_ok=True); shutil.copy(f,d)
    html=(export/'index.html').read_text()
    if 'manifest.webmanifest' not in html:
        apple=(src/'icons'/'apple-touch-icon.png').read_bytes()
        import base64
        head=('<link rel="manifest" href="manifest.webmanifest">'
          '<meta name="theme-color" content="#0b1220">'
          '<meta name="mobile-web-app-capable" content="yes">'
          '<meta name="apple-mobile-web-app-capable" content="yes">'
          '<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">'
          '<meta name="apple-mobile-web-app-title" content="Parcel Viewer">'
          '<link rel="apple-touch-icon" sizes="180x180" href="icons/apple-touch-icon.png">'
          f'<link rel="apple-touch-icon" href="data:image/png;base64,{base64.b64encode(apple).decode()}">'
          '<link rel="icon" sizes="192x192" href="icons/icon-192.png" type="image/png">'
          '<link rel="icon" href="icons/icon-512.svg" type="image/svg+xml">')
        html=html.replace('</head>',head+'</head>',1)
        html=html.replace('</body>','<script src="touch-controls.js"></script><script src="pwa.js" data-sw="sw.js"></script></body>',1)
        (export/'index.html').write_text(html)
    return export
if __name__=='__main__':
    print(make_pwa(sys.argv[1] if len(sys.argv)>1 else 'web-export'))
