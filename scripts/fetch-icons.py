#!/usr/bin/env python3
"""Tải icon thật của 60 app đầu Catalog vào bundle app + widget."""
import json, pathlib, urllib.request, urllib.parse, shutil
root = pathlib.Path(__file__).resolve().parent.parent
catalog = json.loads((root/'EldFolder/Catalog.json').read_text())[:60]
out_dirs = [root/'EldFolder/BundledIcons', root/'EldFolderWidget/BundledIcons']
for d in out_dirs: d.mkdir(exist_ok=True)
for app in catalog:
    bid = app.get('bundleID')
    if not bid: continue
    dest = out_dirs[0]/f"{bid}.png"
    if not dest.exists():
        try:
            q = urllib.parse.urlencode({'bundleId': bid, 'country': 'VN'})
            with urllib.request.urlopen(f'https://itunes.apple.com/lookup?{q}', timeout=15) as r:
                data = json.load(r)
            art = data['results'][0].get('artworkUrl512') or data['results'][0].get('artworkUrl100')
            if art:
                urllib.request.urlretrieve(art, dest)
                print('icon', bid)
        except Exception as e:
            print('skip', bid, e)
    if dest.exists():
        shutil.copy(dest, out_dirs[1]/dest.name)
