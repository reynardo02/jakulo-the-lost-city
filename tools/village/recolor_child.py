"""Farbvariante des Meshy-Kindes (assets/village/village_child.glb): färbt nur das helle,
ungefärbte Tuch um (Haut und Haare bleiben).

Aufruf: python3 tools/village/recolor_child.py assets/village/village_child.glb assets/village/village_child_b.glb 5f7f3a
"""
import io, sys
import numpy as np
from PIL import Image, ImageFilter
sys.path.insert(0, __file__.rsplit('/', 1)[0])
from recolor_villagers import read_glb, write_glb, tint


def main(src, dst, cloth_hex):
    cloth = tuple(int(cloth_hex[i:i + 2], 16) for i in (0, 2, 4))
    j, binc = read_glb(src)
    views = []
    for bv in j['bufferViews']:
        o = bv.get('byteOffset', 0)
        views.append(binc[o:o + bv['byteLength']])
    mat = j['materials'][0]
    image = j['images'][j['textures'][mat['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]
    img = Image.open(io.BytesIO(views[image['bufferView']])).convert('RGB')
    hsv = np.asarray(img.convert('HSV')).astype(np.float32) / 255
    h, s, v = hsv[..., 0] * 360, hsv[..., 1], hsv[..., 2]
    m = (v > 0.5) & (s < 0.45) & (h > 18) & (h < 50)
    m = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32) / 255
    rgb = np.asarray(img).astype(np.float32) / 255
    lum = rgb @ np.array([0.299, 0.587, 0.114], np.float32)
    ref = np.median(lum[m > 0.5])
    out = rgb * (1 - m[..., None]) + tint(rgb, lum, cloth, ref) * m[..., None]
    buf = io.BytesIO()
    Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(buf, 'JPEG', quality=90)
    views[image['bufferView']] = buf.getvalue()
    image['mimeType'] = 'image/jpeg'
    write_glb(dst, j, views)


if __name__ == '__main__':
    main(*sys.argv[1:4])
