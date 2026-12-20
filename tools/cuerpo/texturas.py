# Texturas del cuerpo C (Universal Base Characters) a 1024 px para el móvil.
#   python3 tools/cuerpo/texturas.py <carpeta con las texturas originales de 2048>
# - piel_<sexo>.png: color con el relieve pintado suavizado; alfa = 1 en la piel, 0 en la ropa interior
#   (el shader tiñe solo la piel con el tono elegido).
# - normal_<sexo>.png: normales ya en convención de Godot (verde invertido respecto a las de Unreal).
# - ojos.png: alfa = iris (se tiñe con el color de ojos).
# - pelo_1.png / pelo_2.png: gris claro, se multiplica por el color de pelo.
import sys, os, json, numpy as np
from PIL import Image, ImageFilter
src = sys.argv[1]
dst = os.path.join(os.path.dirname(__file__), '..', '..', 'assets', 'characters', 'cuerpo')
N = 1024
ref = {}

def hsv(a):
    mx = a.max(2); mn = a.min(2)
    s = np.where(mx > 1e-6, (mx - mn) / np.maximum(mx, 1e-6), 0)
    return s, mx

for sexo, col, nor, suave in [('hombre', 'T_Superhero_Male_Dark.png', 'T_Superhero_Male_Normal.png', 0.45),
                             ('mujer', 'T_Superhero_Female_Dark_BaseColor.png', 'T_Superhero_Female_Normal.png', 0.25)]:
    im = Image.open(os.path.join(src, col)).convert('RGB').resize((N, N), Image.LANCZOS)
    a = np.asarray(im).astype(np.float32) / 255.0
    s, v = hsv(a)
    ropa = (s < 0.3) & (v < 0.42)
    # borde de la ropa interior hacia la piel: así el canto se tiñe con el tono elegido (sin silueta clara)
    m = Image.fromarray((ropa * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.7))
    ropa_f = np.asarray(m).astype(np.float32) / 255.0
    piel = 1.0 - ropa_f
    # relieve pintado (abdominales, músculos): resta parte del detalle medio solo en la piel
    blur = np.asarray(im.filter(ImageFilter.GaussianBlur(14))).astype(np.float32) / 255.0
    a2 = a - (a - blur) * suave * piel[..., None]
    sk = a2[piel > 0.95]
    ref[sexo] = np.median(sk, axis=0).round(4).tolist()
    out = np.dstack([np.clip(a2, 0, 1), piel])
    Image.fromarray((out * 255 + 0.5).astype(np.uint8), 'RGBA').save(os.path.join(dst, 'piel_%s.png' % sexo))
    Image.open(os.path.join(src, nor)).convert('RGB').resize((N, N), Image.LANCZOS).save(os.path.join(dst, 'normal_%s.png' % sexo))

e = Image.open(os.path.join(src, 'T_Eye_Brown.png')).convert('RGB')
a = np.asarray(e).astype(np.float32) / 255.0
s, v = hsv(a)
oscuro = v < 0.5
ys, xs = np.nonzero(oscuro)
cy, cx = np.median(ys), np.median(xs)
yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
d = np.hypot(yy - cy, xx - cx)
r = np.sqrt((oscuro & (d < a.shape[0] * 0.2)).sum() / np.pi)   # radio del círculo de igual área
iris = np.clip((r * 1.05 - d) / 2.0, 0, 1)
ref['ojos'] = np.median(a[(d < r) & (v > 0.15)], axis=0).round(4).tolist()
Image.fromarray((np.dstack([a, iris]) * 255 + 0.5).astype(np.uint8), 'RGBA').save(os.path.join(dst, 'ojos.png'))

for k in (1, 2):
    Image.open(os.path.join(src, 'T_Hair_%d_BaseColor.png' % k)).convert('RGB').resize((N, N), Image.LANCZOS).save(os.path.join(dst, 'pelo_%d.png' % k))
    h = np.asarray(Image.open(os.path.join(dst, 'pelo_%d.png' % k))).astype(np.float32) / 255.0
    ref['pelo_%d' % k] = round(float(h.mean()), 4)
json.dump(ref, open(os.path.join(dst, 'referencia.json'), 'w'), indent=1)
print(json.dumps(ref))
