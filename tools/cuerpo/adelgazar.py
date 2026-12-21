# Adelgaza un cuerpo glTF con piel: acerca cada vértice al eje de sus huesos (sin cambiar el esqueleto).
#   python3 tools/cuerpo/adelgazar.py entrada.gltf salida.gltf adelgazado|delgado|musculado
#   (adelgazado = jugador y vecinos; delgado = infectados comunes; musculado = el cuerpo original, infectados grandes)
import json, struct, sys, numpy as np, os
src, dst, perfil = sys.argv[1], sys.argv[2], sys.argv[3]
PERF = {
 # hueso: (lateral, frente) — 1 = igual
 'adelgazado': {'clavicle': (.84,.84), 'upperarm': (.78,.78), 'lowerarm': (.84,.84), 'neck_01': (.85,.85),
            'spine_03': (.86,.86), 'spine_02': (.88,.9), 'spine_01': (.92,.93), 'pelvis': (.96,.96),
            'thigh': (.86,.86), 'calf': (.88,.88)},
 'delgado': {'clavicle': (.74,.74), 'upperarm': (.66,.66), 'lowerarm': (.74,.74), 'neck_01': (.76,.76),
            'spine_03': (.78,.8), 'spine_02': (.8,.84), 'spine_01': (.86,.88), 'pelvis': (.92,.92),
            'thigh': (.76,.76), 'calf': (.8,.8)},
 'musculado': {},
}[perfil]
g = json.load(open(src))
binp = os.path.join(os.path.dirname(src), g['buffers'][0]['uri'])
buf = bytearray(open(binp, 'rb').read())
def acc(i):
    a = g['accessors'][i]; bv = g['bufferViews'][a['bufferView']]
    off = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    n = {'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
    dt = {5126: np.float32, 5123: np.uint16, 5121: np.uint8}[a['componentType']]
    arr = np.frombuffer(bytes(buf[off: off + a['count'] * n * np.dtype(dt).itemsize]), dtype=dt).reshape(a['count'], n)
    if a.get('normalized'): arr = arr.astype(np.float32) / np.iinfo(dt).max
    return arr, off
skin = g['skins'][0]
ibm, _ = acc(skin['inverseBindMatrices'])
glob = [np.linalg.inv(m.reshape(4, 4).T) for m in ibm]   # glTF guarda por columnas
names = [g['nodes'][j]['name'] for j in skin['joints']]
children = {i: g['nodes'][j].get('children', []) for i, j in enumerate(skin['joints'])}
node2idx = {j: i for i, j in enumerate(skin['joints'])}
heads = np.array([m[:3, 3] for m in glob])
tails = []
for i in range(len(names)):
    ch = [node2idx[c] for c in children[i] if c in node2idx]
    tails.append(heads[ch[0]] if ch else heads[i] + glob[i][:3, 1] * 0.08)
tails = np.array(tails)
def factor(n):
    base = n[:-2] if n.endswith('_l') or n.endswith('_r') else n
    return PERF.get(base, (1.0, 1.0))
fac = np.array([factor(n) for n in names])
for mesh in g['meshes']:
    for prim in mesh['primitives']:
        P, poff = acc(prim['attributes']['POSITION'])
        J, _ = acc(prim['attributes']['JOINTS_0'])
        W, _ = acc(prim['attributes']['WEIGHTS_0'])
        P = P.astype(np.float64)
        out = np.zeros_like(P)
        wsum = np.zeros(len(P))
        for k in range(4):
            j = J[:, k].astype(int); w = W[:, k].astype(np.float64)
            h = heads[j]; t = tails[j]
            seg = t - h; L2 = np.maximum((seg * seg).sum(1), 1e-9)
            u = np.clip(((P - h) * seg).sum(1) / L2, 0, 1)
            p = h + seg * u[:, None]
            d = P - p
            X = np.array([glob[x][:3, 0] for x in j]); Y = np.array([glob[x][:3, 1] for x in j]); Z = np.array([glob[x][:3, 2] for x in j])
            for M in (X, Y, Z):
                M /= np.linalg.norm(M, axis=1)[:, None]
            dx = (d * X).sum(1); dy = (d * Y).sum(1); dz = (d * Z).sum(1)
            f = fac[j]
            vb = p + X * (dx * f[:, 0])[:, None] + Y * dy[:, None] + Z * (dz * f[:, 1])[:, None]
            out += vb * w[:, None]; wsum += w
        out /= np.maximum(wsum, 1e-9)[:, None]
        newP = out.astype(np.float32)
        buf[poff: poff + newP.nbytes] = newP.tobytes()
        a = g['accessors'][prim['attributes']['POSITION']]
        a['min'] = newP.min(0).tolist(); a['max'] = newP.max(0).tolist()
nb = os.path.splitext(os.path.basename(dst))[0] + '.bin'
g['buffers'][0]['uri'] = nb
open(os.path.join(os.path.dirname(dst), nb), 'wb').write(buf)
json.dump(g, open(dst, 'w'))
print(dst, 'ok')
