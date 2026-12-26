"""Fetch small App Store artwork into both targets during build only."""
import concurrent.futures as cf, subprocess, json, pathlib, urllib.request, re
apps = json.loads(pathlib.Path("EldFolder/Catalog.json").read_text())
links = {}
def read(url):
    with urllib.request.urlopen(url, timeout=9) as r:
        return r.read(2_000_000)
apps = apps[:90] + [a for a in apps[90:] if a.get("trackID") == 1235601864]
ids = [str(a['trackID']) for a in apps if a.get('trackID')]
for country in ['vn','us']:
    for i in range(0,len(ids),40):
        try:
            result = json.loads(read('https://itunes.apple.com/lookup?country='+country+'&id='+','.join(ids[i:i+40])))
            for app in result['results']:
                if app.get('artworkUrl100'):
                    links.setdefault(app['trackId'],app)
        except Exception as err: print(type(err).__name__)
out = pathlib.Path('build-artwork')
out.mkdir(exist_ok=True,parents=True)
def fetch(a):
    bid = a.get('bundleID')
    if not bid or not re.fullmatch('[A-Za-z0-9._-]+',bid): return
    try:
        info = links.get(a.get('trackID'))
        if not info:
            result = json.loads(read('https://itunes.apple.com/lookup?bundleId='+bid+'&country=vn'))
            info = result['results'][0]
        for art in [info.get('artworkUrl512'),info.get('artworkUrl100')]:
            if not art or not re.match(r'https://[a-z0-9.-]+\.mzstatic\.com/',art):continue
            try:
                data = read(art)
                if data[:2] not in [b'\x89P',b'\xff\xd8']: continue
                path = out/(bid+('.jpg' if data[:2] == b'\xff\xd8' else '.png'))
                path.write_bytes(data)
                if art == info.get('artworkUrl512'):
                    subprocess.run(['sips','-Z','256',str(path)],stdout=subprocess.DEVNULL,check=True)
                return
            except Exception: continue
    except Exception: pass
with cf.ThreadPoolExecutor(8) as pool: list(pool.map(fetch,apps))
print("Icons packaged:",len(list(out.glob("*.*"))))
