import pathlib, sys, tempfile
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent.parent/'scripts'))
from make_pwa import make_pwa, sanitize_slug
def test_make_pwa_idempotent():
    with tempfile.TemporaryDirectory() as d:
        p=pathlib.Path(d); (p/'index.html').write_text('<html><head></head><body></body></html>')
        make_pwa(p); make_pwa(p)
        html=(p/'index.html').read_text()
        assert html.count('manifest.webmanifest')==1 and 'apple-mobile-web-app-capable' in html
        assert (p/'sw.js').exists() and (p/'manifest.webmanifest').exists() and (p/'icons/icon-512.svg').exists()
def test_per_parcel_cache_name():
    with tempfile.TemporaryDirectory() as d:
        p=pathlib.Path(d)/'Coburg Ave 5337!'/'web-export'; p.mkdir(parents=True)
        (p/'index.html').write_text('<html><head></head><body></body></html>')
        make_pwa(p)  # slug derived from parent dir
        sw=(p/'sw.js').read_text()
        assert "CACHE_PREFIX='heli-pwa-coburg-ave-5337-'" in sw and "'v5'" in sw
        assert '__PARCEL_SLUG__' not in sw and '__CACHE_VERSION__' not in sw
        # deletion scoped to own prefix; lookups scoped to own cache
        assert 'k.startsWith(CACHE_PREFIX)&&k!==VERSION' in sw
        assert 'caches.match(' not in sw
        make_pwa(p, slug='Other Parcel', version=6)
        sw=(p/'sw.js').read_text()
        assert "CACHE_PREFIX='heli-pwa-other-parcel-'" in sw and "'v6'" in sw
    assert sanitize_slug('  APN 3514-44-3157 ' )=='apn-3514-44-3157'
    assert sanitize_slug('!!!')=='parcel'
if __name__=='__main__':
    test_make_pwa_idempotent(); test_per_parcel_cache_name(); print('test_pwa ok')
