import pathlib, sys, tempfile
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent.parent/'scripts'))
from make_pwa import make_pwa
def test_make_pwa_idempotent():
    with tempfile.TemporaryDirectory() as d:
        p=pathlib.Path(d); (p/'index.html').write_text('<html><head></head><body></body></html>')
        make_pwa(p); make_pwa(p)
        html=(p/'index.html').read_text()
        assert html.count('manifest.webmanifest')==1 and 'apple-mobile-web-app-capable' in html
        assert (p/'sw.js').exists() and (p/'manifest.webmanifest').exists() and (p/'icons/icon-512.svg').exists()
if __name__=='__main__':
    test_make_pwa_idempotent(); print('test_pwa ok')
