#!/bin/sh
# Rehace los recursos del cuerpo C desde third_party/ubc (CC0, Quaternius).
#   sh tools/cuerpo/preparar.sh [carpeta con las texturas originales de 2048]
set -e
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
python3 tools/cuerpo/adelgazar.py third_party/ubc/Superhero_Male_FullBody.gltf "$T/hombre.gltf" adelgazado
python3 tools/cuerpo/adelgazar.py third_party/ubc/Superhero_Female_FullBody.gltf "$T/mujer.gltf" adelgazado
# infectados: delgado (comunes), normal y musculado (grandes); importar.gd les quita triángulos
python3 tools/cuerpo/adelgazar.py third_party/ubc/Superhero_Male_FullBody.gltf "$T/inf_m_delgado.gltf" delgado
python3 tools/cuerpo/adelgazar.py third_party/ubc/Superhero_Male_FullBody.gltf "$T/inf_m_normal.gltf" adelgazado
python3 tools/cuerpo/adelgazar.py third_party/ubc/Superhero_Male_FullBody.gltf "$T/inf_m_musculado.gltf" musculado
python3 tools/cuerpo/adelgazar.py third_party/ubc/Superhero_Female_FullBody.gltf "$T/inf_f_delgado.gltf" delgado
cp third_party/ubc/Hair_* "$T/"
# sin texturas (el juego pone las suyas): así Godot no busca imágenes que no están
python3 - "$T" <<'PY'
import json, sys, glob
for f in glob.glob(sys.argv[1] + '/*.gltf'):
    g = json.load(open(f))
    for k in ('images', 'textures', 'samplers'):
        g.pop(k, None)
    for m in g.get('materials', []):
        m.pop('normalTexture', None)
        m.get('pbrMetallicRoughness', {}).pop('baseColorTexture', None)
        m.get('pbrMetallicRoughness', {}).pop('metallicRoughnessTexture', None)
    json.dump(g, open(f, 'w'))
PY
godot --headless -s res://tools/cuerpo/importar.gd -- "$T"
# ropa a la medida de cada cuerpo (y qué piel tapa cada prenda, en el UV2 de la piel)
godot --headless -s res://tools/cuerpo/exportar_ropa.gd -- "$T"
python3 tools/cuerpo/ropa.py "$T"
rm -rf assets/characters/cuerpo/ropa
godot --headless -s res://tools/cuerpo/exportar_ropa.gd -- "$T" montar
if [ -n "$1" ]; then python3 tools/cuerpo/texturas.py "$1"; fi
python3 tools/cuerpo/infectado.py   # máscara de sangre, manchas, venas y heridas de los infectados
rm -rf "$T"
