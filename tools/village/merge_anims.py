"""Hängt Animationen aus anderen Meshy-GLBs (gleiches Rig) an ein GLB an und benennt sie um.

Aufruf:
  python3 tools/village/merge_anims.py ziel.glb basis.glb Walk [weiteres.glb Idle ...]
Die erste Animation von basis.glb heißt danach wie angegeben (z. B. Walk), aus jedem weiteren
GLB wird dessen erste Animation übernommen. Kanäle werden über die Knotennamen zugeordnet.
"""
import json, sys
sys.path.insert(0, __file__.rsplit('/', 1)[0])
from recolor_villagers import read_glb, write_glb


def views_of(j, binc):
    out = []
    for bv in j['bufferViews']:
        o = bv.get('byteOffset', 0)
        out.append(binc[o:o + bv['byteLength']])
    return out


def main(dst, base, base_name, extra):
    j, b = read_glb(base)
    views = views_of(j, b)
    j['animations'] = j['animations'][:1]
    j['animations'][0]['name'] = base_name
    node_by_name = {n['name']: i for i, n in enumerate(j['nodes'])}
    for path, name in extra:
        k, kb = read_glb(path)
        kviews = views_of(k, kb)
        anim = k['animations'][0]
        acc_map = {}

        def take(ai):
            if ai in acc_map:
                return acc_map[ai]
            a = dict(k['accessors'][ai])
            bv = dict(k['bufferViews'][a['bufferView']])
            bv.pop('byteOffset', None)
            bv['buffer'] = 0
            j['bufferViews'].append(bv)
            views.append(kviews[a['bufferView']])
            a['bufferView'] = len(j['bufferViews']) - 1
            j['accessors'].append(a)
            acc_map[ai] = len(j['accessors']) - 1
            return acc_map[ai]

        samplers = []
        for s in anim['samplers']:
            samplers.append({'input': take(s['input']), 'output': take(s['output']),
                             'interpolation': s.get('interpolation', 'LINEAR')})
        channels = []
        for ch in anim['channels']:
            node_name = k['nodes'][ch['target']['node']]['name']
            if node_name not in node_by_name:
                continue
            channels.append({'sampler': ch['sampler'],
                             'target': {'node': node_by_name[node_name], 'path': ch['target']['path']}})
        j['animations'].append({'name': name, 'samplers': samplers, 'channels': channels})
    write_glb(dst, j, views)


if __name__ == '__main__':
    args = sys.argv[1:]
    extra = [(args[i], args[i + 1]) for i in range(3, len(args), 2)]
    main(args[0], args[1], args[2], extra)
