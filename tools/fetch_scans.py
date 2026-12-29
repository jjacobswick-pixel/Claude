"""Downloads the photo-scanned materials and models from Poly Haven (all CC0). Run: python3 tools/fetch_scans.py"""
import json, urllib.request, concurrent.futures as cf
from pathlib import Path
A = Path(__file__).parent.parent / 'assets'
TEXTURES = dict(litter='forest_leaves_03', soil='mud_forest', stone='mossy_rock', moss='concrete_moss', bark='bark_brown_02')
MODELS = ['fern_02', 'boulder_01', 'dead_tree_trunk_02', 'root_cluster_01']

def get(url):
    return urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'asset-fetcher/1.0'}), timeout=90).read()

def texture(item):
    name, src = item; d = json.loads(get('https://api.polyhaven.com/files/' + src))
    (A / f'textures/{name}_albedo.jpg').write_bytes(get(d['Diffuse']['2k']['jpg']['url']))
    (A / f'textures/{name}_normal.jpg').write_bytes(get(d['nor_gl']['2k']['jpg']['url']))

def model(name):
    g = json.loads(get('https://api.polyhaven.com/files/' + name))['gltf']['1k']['gltf']; out = A / 'scans' / name
    for path, url in [(name + '.gltf', g['url'])] + [(k, v['url']) for k, v in g['include'].items()]:
        p = (out / path).resolve(); assert p.is_relative_to(out.resolve()), path
        p.parent.mkdir(parents=True, exist_ok=True); p.write_bytes(get(url))

if __name__ == '__main__':
    with cf.ThreadPoolExecutor(6) as e: list(e.map(texture, TEXTURES.items())); list(e.map(model, MODELS))
