"""Leuchttextur fürs goldene Auge (Level 9): Der Bernstein in der Mitte leuchtet, das Gold kaum.

Sucht im GLB die Dreiecke der Iris (nah an der Achse, vorn), malt sie im UV-Raum als Maske und
multipliziert sie mit der Farbtextur.
Aufruf: python3 tools/meshy/eye_glow.py assets/props/level9/golden_eye.glb assets/props/level9/golden_eye_glow.jpg
"""
import io, json, struct, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
IRIS = 0.40      # Radius der Iris im Verhältnis zum Radius der Kugel
data = open(sys.argv[1], 'rb').read()
length = struct.unpack('<I', data[12:16])[0]
doc = json.loads(data[20:20 + length])
blob = data[28 + length:]
KIND = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}


def read(index):
    a = doc['accessors'][index]
    v = doc['bufferViews'][a['bufferView']]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]
    start = v.get('byteOffset', 0) + a.get('byteOffset', 0)
    return np.frombuffer(blob, KIND[a['componentType']], a['count'] * n, start).reshape(-1, n)


part = doc['meshes'][0]['primitives'][0]
pos, uv, tri = read(part['attributes']['POSITION']), read(part['attributes']['TEXCOORD_0']), read(part['indices']).reshape(-1, 3)
mid = pos[tri].mean(1)
full = np.abs(pos[:, :2]).max()
iris = (np.hypot(mid[:, 0], mid[:, 1]) < IRIS * full) & (mid[:, 2] > 0)
mask = Image.new('L', (SIZE, SIZE), 0)
draw = ImageDraw.Draw(mask)
for t in tri[iris]:
    draw.polygon([tuple(p) for p in uv[t] * SIZE], fill=255, outline=255)
mask = np.asarray(mask.filter(ImageFilter.GaussianBlur(3)), np.float32)[..., None] / 255
mat = doc['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']
view = doc['bufferViews'][doc['images'][doc['textures'][mat]['source']]['bufferView']]
start = view.get('byteOffset', 0)
color = Image.open(io.BytesIO(blob[start:start + view['byteLength']])).convert('RGB').resize((SIZE, SIZE), Image.LANCZOS)
glow = np.asarray(color, np.float32) * (0.12 + 0.88 * mask)
Image.fromarray(glow.clip(0, 255).astype(np.uint8)).save(sys.argv[2], quality=90)
print('%d von %d Dreiecken gehören zur Iris' % (iris.sum(), len(tri)))
