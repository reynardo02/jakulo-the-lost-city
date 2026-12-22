"""Färbt assets/village/villager.glb in Varianten um (Haare und Tuch), Rest des GLB bleibt gleich.

Aufruf (Paul 22.12., Dorfbewohner unterscheidbar):
  python3 tools/village/recolor_villagers.py assets/village/villager.glb assets/village/villager_amaru.glb - 2c4473
  python3 tools/village/recolor_villagers.py assets/village/villager.glb assets/village/villager_a.glb 1e1814 7a3222
  python3 tools/village/recolor_villagers.py assets/village/villager.glb assets/village/villager_b.glb 3e2818 3f5a2a
  python3 tools/village/recolor_villagers.py assets/village/villager.glb assets/village/villager_c.glb 221a14 8f6a28
Argumente: Quelle, Ziel, Haarfarbe (Hex oder - = unverändert), Tuchfarbe.
Kopf/Hände/Füße werden über die Knochengewichte erkannt, damit Gesicht und Nägel nicht mitgefärbt werden.
Braucht numpy und Pillow. Danach Godot einmal importieren lassen.
"""
import json, struct, sys, io
import numpy as np
from PIL import Image, ImageFilter

def read_glb(p):
    f = open(p, 'rb').read()
    l = struct.unpack('<I', f[12:16])[0]
    j = json.loads(f[20:20+l])
    b0 = 20 + l + 8
    blen = struct.unpack('<I', f[20+l:24+l])[0]
    return j, f[b0:b0+blen]

def write_glb(p, j, views):
    # views: list of bytes per bufferView
    out = bytearray()
    for i, data in enumerate(views):
        while len(out) % 4: out.append(0)
        j['bufferViews'][i]['byteOffset'] = len(out)
        j['bufferViews'][i]['byteLength'] = len(data)
        out += data
    while len(out) % 4: out.append(0)
    j['buffers'][0]['byteLength'] = len(out)
    js = json.dumps(j, separators=(',', ':')).encode()
    while len(js) % 4: js += b' '
    total = 12 + 8 + len(js) + 8 + len(out)
    with open(p, 'wb') as f:
        f.write(struct.pack('<III', 0x46546C67, 2, total))
        f.write(struct.pack('<II', len(js), 0x4E4F534A)); f.write(js)
        f.write(struct.pack('<II', len(out), 0x004E4942)); f.write(out)

HEAD = {'Head', 'head_end', 'headfront'}
EXTREM = {'LeftHand', 'RightHand', 'LeftFoot', 'RightFoot', 'LeftToeBase', 'RightToeBase'}

def acc(j, binc, i):
    a = j['accessors'][i]; bv = j['bufferViews'][a['bufferView']]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a['type']]
    dt = {5126: np.float32, 5121: np.uint8, 5123: np.uint16, 5125: np.uint32}[a['componentType']]
    o = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    arr = np.frombuffer(binc, dt, a['count'] * n, o)
    return arr.reshape(-1, n) if n > 1 else arr

def regions(j, binc, size):
    """0 = nicht belegt, 1 = Kopf, 2 = Hände/Füße, 3 = Körper (Kleidung erlaubt)."""
    from PIL import ImageDraw
    prim = j['meshes'][0]['primitives'][0]
    uv = acc(j, binc, prim['attributes']['TEXCOORD_0'])
    jo = acc(j, binc, prim['attributes']['JOINTS_0']); we = acc(j, binc, prim['attributes']['WEIGHTS_0'])
    idx = acc(j, binc, prim['indices']).reshape(-1, 3)
    names = [j['nodes'][i]['name'] for i in j['skins'][0]['joints']]
    dom = jo[np.arange(len(jo)), np.argmax(we, axis=1)]
    vreg = np.array([1 if names[d] in HEAD else 2 if names[d] in EXTREM else 3 for d in dom])
    reg = Image.new('L', size, 0); dr = ImageDraw.Draw(reg)
    W, H = size
    for t in idx:
        r = np.bincount(vreg[t], minlength=4).argmax()
        dr.polygon([(uv[k][0] * W, uv[k][1] * H) for k in t], fill=int(r))
    from PIL import ImageFilter as F
    out = np.asarray(reg).copy()
    # Ränder der UV-Inseln mitfärben (sonst Nähte durch Filterung/Mipmaps).
    for _ in range(3):
        grown = np.asarray(Image.fromarray(out).filter(F.MaxFilter(5)))
        out = np.where(out == 0, grown, out)
    return out

def masks(img):
    hsv = np.asarray(img.convert('HSV')).astype(np.float32) / 255
    h, s, v = hsv[..., 0] * 360, hsv[..., 1], hsv[..., 2]
    hair = (s < 0.16) & (v > 0.38)
    skin = (s >= 0.42) & (h < 32) & (v > 0.3)
    cloth = ~hair & ~skin
    def soft(m):
        return np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.5))).astype(np.float32) / 255
    return soft(hair), soft(cloth), v

def tint(rgb, lum, target, ref):
    # Farbe = Ziel * relative Helligkeit (Detail bleibt erhalten)
    t = np.array(target, np.float32) / 255
    return np.clip(t[None, None, :] * (lum / ref)[..., None], 0, 1)

def recolor(src, dst, hair=None, cloth=None):
    j, binc = read_glb(src)
    views = []
    for bv in j['bufferViews']:
        o = bv.get('byteOffset', 0); views.append(binc[o:o+bv['byteLength']])
    mat = j['materials'][0]
    tex = j['textures'][mat['pbrMetallicRoughness']['baseColorTexture']['index']]
    vi = j['images'][tex['source']]['bufferView']
    img = Image.open(io.BytesIO(views[vi])).convert('RGB')
    rgb = np.asarray(img).astype(np.float32) / 255
    mh, mc, v = masks(img)
    reg = regions(j, binc, img.size)
    mh = mh * (reg == 1)
    mc = mc * (reg == 3)
    lum = rgb @ np.array([0.299, 0.587, 0.114], np.float32)
    out = rgb.copy()
    if hair:
        ref = np.median(lum[mh > 0.5])
        out = out * (1 - mh[..., None]) + tint(rgb, lum, hair, ref) * mh[..., None]
    if cloth:
        ref = np.median(lum[mc > 0.5])
        out = out * (1 - mc[..., None]) + tint(rgb, lum, cloth, ref) * mc[..., None]
    buf = io.BytesIO()
    Image.fromarray((out * 255).astype(np.uint8)).save(buf, 'JPEG', quality=90)
    views[vi] = buf.getvalue()
    write_glb(dst, j, views)

if __name__ == '__main__':
    src, dst = sys.argv[1], sys.argv[2]
    hx = lambda s: tuple(int(s[i:i+2], 16) for i in (0, 2, 4)) if s != '-' else None
    recolor(src, dst, hx(sys.argv[3]), hx(sys.argv[4]))
