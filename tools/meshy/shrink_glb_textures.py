"""Verkleinert die eingebetteten Texturen eines GLB (ohne Blender, z. B. in der Cloud).

Aufruf: python3 tools/meshy/shrink_glb_textures.py <quelle.glb> <ziel.glb> <kantenlänge, z. B. 1024> [sättigung, z. B. 0.7]
Texturen werden auf die Kantenlänge verkleinert und als JPEG (mit Alpha: PNG) neu eingebettet.
Genutzt für die Meshy-Deko der Schaltkammer (nach Meshy-Remesh).
"""
import json, struct, sys, io
from PIL import Image, ImageEnhance
src, dst, size = sys.argv[1], sys.argv[2], int(sys.argv[3])
# Meshy färbt "red-brown stone" gern wie Terrakotta: Farbtextur auf Wunsch entsättigen (Level 9)
saturation = float(sys.argv[4]) if len(sys.argv) > 4 else 1.0
data = open(src, 'rb').read()
magic, ver, total = struct.unpack('<III', data[:12])
off = 12; chunks = []
while off < len(data):
    ln, typ = struct.unpack('<II', data[off:off+8]); chunks.append((typ, data[off+8:off+8+ln])); off += 8 + ln
gj = json.loads(chunks[0][1]); binc = chunks[1][1]
views = gj['bufferViews']
blobs = []
for i, v in enumerate(views):
    blobs.append(binc[v.get('byteOffset', 0): v.get('byteOffset', 0) + v['byteLength']])
colors = {gj['textures'][m['pbrMetallicRoughness']['baseColorTexture']['index']]['source'] for m in gj.get('materials', []) if 'baseColorTexture' in m.get('pbrMetallicRoughness', {})}
for index, img in enumerate(gj.get('images', [])):
    if 'bufferView' not in img: continue
    bv = img['bufferView']
    im = Image.open(io.BytesIO(blobs[bv]))
    if max(im.size) > size:
        im = im.resize((size, size) if im.size[0] == im.size[1] else (size, int(im.size[1] * size / im.size[0])), Image.LANCZOS)
    if saturation != 1.0 and index in colors:
        im = ImageEnhance.Color(im.convert('RGB')).enhance(saturation)
    out = io.BytesIO()
    if im.mode in ('RGBA', 'LA') and im.getextrema()[-1][0] < 255:
        im.save(out, 'PNG'); img['mimeType'] = 'image/png'
    else:
        im.convert('RGB').save(out, 'JPEG', quality=88); img['mimeType'] = 'image/jpeg'
    blobs[bv] = out.getvalue()
newbin = b''; 
for i, v in enumerate(views):
    while len(newbin) % 4: newbin += b'\0'
    v['byteOffset'] = len(newbin); v['byteLength'] = len(blobs[i]); newbin += blobs[i]
while len(newbin) % 4: newbin += b'\0'
gj['buffers'][0]['byteLength'] = len(newbin)
js = json.dumps(gj, separators=(',', ':')).encode()
while len(js) % 4: js += b' '
outb = struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(newbin)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(newbin), 0x004E4942) + newbin
open(dst, 'wb').write(outb)
print(dst, len(outb) // 1024, 'KB', [i.get('mimeType') for i in gj.get('images', [])])
