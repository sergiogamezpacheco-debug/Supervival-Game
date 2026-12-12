#!/usr/bin/env python3
"""Manual técnico completo de Supervival en PDF (para pasárselo a otra IA o a otra persona).

    python3 tools/manual/generar_manual.py [salida.pdf]

Junta en un solo documento:
  - el texto escrito a mano de este script (arquitectura, flujo de trabajo y guías paso a paso),
  - CLAUDE.md, README.md y todos los docs/*.md tal cual,
  - una referencia generada del código (cada script: para qué sirve, señales, variables y funciones con sus
    comentarios ##) y de los datos (esquema de cada data/*.json, tablas de contenido, equilibrio),
  - la lista de tests.
Se regenera en cualquier momento: así nunca se queda viejo.
"""
import glob
import json
import os
import re
import subprocess
import sys
from datetime import date

from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.units import cm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import (KeepTogether, PageBreak, Paragraph, SimpleDocTemplate, Spacer, Table,
                                TableStyle)
from reportlab.platypus.tableofcontents import TableOfContents

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "docs", "Supervival_manual_tecnico.pdf")

# ------------------------------------------------------------------ fuentes y estilos
FD = "/usr/share/fonts/truetype/dejavu/"
pdfmetrics.registerFont(TTFont("Sans", FD + "DejaVuSans.ttf"))
pdfmetrics.registerFont(TTFont("Sans-B", FD + "DejaVuSans-Bold.ttf"))
pdfmetrics.registerFont(TTFont("Sans-I", FD + "DejaVuSans-Oblique.ttf"))
pdfmetrics.registerFont(TTFont("Sans-BI", FD + "DejaVuSans-BoldOblique.ttf"))
pdfmetrics.registerFont(TTFont("Mono", FD + "DejaVuSansMono.ttf"))
pdfmetrics.registerFont(TTFont("Mono-B", FD + "DejaVuSansMono-Bold.ttf"))
from reportlab.pdfbase.pdfmetrics import registerFontFamily  # noqa: E402

registerFontFamily("Sans", normal="Sans", bold="Sans-B", italic="Sans-I", boldItalic="Sans-BI")
registerFontFamily("Mono", normal="Mono", bold="Mono-B", italic="Mono", boldItalic="Mono-B")

INK = colors.HexColor("#2b2418")
ACCENT = colors.HexColor("#8c1c12")
SOFT = colors.HexColor("#5a4a32")
CODEBG = colors.HexColor("#f3efe6")

S = {
    "title": ParagraphStyle("title", fontName="Sans-B", fontSize=30, leading=36, textColor=INK, alignment=TA_CENTER),
    "subtitle": ParagraphStyle("subtitle", fontName="Sans", fontSize=14, leading=20, textColor=SOFT, alignment=TA_CENTER),
    "h1": ParagraphStyle("h1", fontName="Sans-B", fontSize=20, leading=26, textColor=ACCENT, spaceBefore=6, spaceAfter=10),
    "h2": ParagraphStyle("h2", fontName="Sans-B", fontSize=15, leading=20, textColor=INK, spaceBefore=12, spaceAfter=6),
    "h3": ParagraphStyle("h3", fontName="Sans-B", fontSize=12, leading=16, textColor=INK, spaceBefore=9, spaceAfter=4),
    "h4": ParagraphStyle("h4", fontName="Sans-B", fontSize=10.5, leading=14, textColor=SOFT, spaceBefore=6, spaceAfter=3),
    "body": ParagraphStyle("body", fontName="Sans", fontSize=9.5, leading=13.5, textColor=INK, spaceAfter=5),
    "small": ParagraphStyle("small", fontName="Sans", fontSize=8, leading=10.5, textColor=INK),
    "cell": ParagraphStyle("cell", fontName="Sans", fontSize=7.8, leading=10, textColor=INK),
    "cellh": ParagraphStyle("cellh", fontName="Sans-B", fontSize=7.8, leading=10, textColor=colors.white),
    "code": ParagraphStyle("code", fontName="Mono", fontSize=7.6, leading=10, textColor=INK, backColor=CODEBG,
                           borderPadding=(4, 5, 4, 5), spaceBefore=3, spaceAfter=7, leftIndent=4, rightIndent=4),
    "func": ParagraphStyle("func", fontName="Mono-B", fontSize=8, leading=10.5, textColor=ACCENT, spaceBefore=3),
    "funcdoc": ParagraphStyle("funcdoc", fontName="Sans", fontSize=8.3, leading=11, textColor=INK, leftIndent=12, spaceAfter=2),
}
for lvl in range(1, 7):
    S["li%d" % lvl] = ParagraphStyle("li%d" % lvl, parent=S["body"], leftIndent=12 * lvl, bulletIndent=12 * lvl - 9,
                                    spaceAfter=2)


def esc(t):
    return t.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def inline(t):
    """Markdown en línea: `código`, **negrita**, *cursiva*, [texto](enlace)."""
    parts = re.split(r"(`[^`]+`)", t)
    out = []
    for p in parts:
        if p.startswith("`") and p.endswith("`") and len(p) > 1:
            out.append('<font name="Mono" color="#7a1d14">%s</font>' % esc(p[1:-1]))
        else:
            p = esc(p)
            p = re.sub(r"\*\*([^*]+)\*\*", r"<b>\1</b>", p)
            p = re.sub(r"(?<![\w*])\*([^*\n]+)\*(?![\w*])", r"<i>\1</i>", p)
            p = re.sub(r"\[([^\]]+)\]\(([^)]+)\)", r"\1 (\2)", p)
            out.append(p)
    return "".join(out)


class Doc:
    """Acumula párrafos y tablas (flowables) a partir de markdown sencillo."""

    def __init__(self):
        self.story = []

    def h(self, level, text, toc=True):
        p = Paragraph(inline(text), S["h%d" % min(level, 4)])
        p._toc = (level, text) if toc and level <= 3 else None
        self.story.append(p)

    def p(self, text, style="body"):
        self.story.append(Paragraph(inline(text), S[style]))

    def code(self, text):
        lines = text.rstrip("\n").split("\n")
        # trozos de 60 líneas para que pueda partirse entre páginas
        for i in range(0, len(lines), 60):
            chunk = lines[i:i + 60]
            html = "<br/>".join(esc(l).replace(" ", "&nbsp;") or "&nbsp;" for l in chunk)
            self.story.append(Paragraph(html, S["code"]))

    def table(self, rows, widths=None, header=True):
        if not rows:
            return
        ncol = max(len(r) for r in rows)
        rows = [list(r) + [""] * (ncol - len(r)) for r in rows]
        data = []
        for i, r in enumerate(rows):
            st = S["cellh"] if header and i == 0 else S["cell"]
            data.append([Paragraph(inline(str(c)), st) for c in r])
        total = A4[0] - 3.2 * cm
        if widths is None:
            # ancho según lo largo del texto de cada columna
            lens = [max(8, min(60, max(len(str(r[c])) for r in rows))) for c in range(ncol)]
            s = sum(lens)
            widths = [total * l / s for l in lens]
        else:
            widths = [total * w for w in widths]
        t = Table(data, colWidths=widths, repeatRows=1 if header else 0)
        style = [("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#b9ab8c")),
                 ("VALIGN", (0, 0), (-1, -1), "TOP"),
                 ("LEFTPADDING", (0, 0), (-1, -1), 3), ("RIGHTPADDING", (0, 0), (-1, -1), 3),
                 ("TOPPADDING", (0, 0), (-1, -1), 2), ("BOTTOMPADDING", (0, 0), (-1, -1), 2),
                 ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.HexColor("#f7f3ea")])]
        if header:
            style.append(("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#4a3a24")))
        t.setStyle(TableStyle(style))
        self.story.append(t)
        self.story.append(Spacer(1, 6))

    def markdown(self, text, base_level=1):
        """Markdown de los docs del repositorio: títulos, listas, tablas, bloques de código y párrafos."""
        lines = text.split("\n")
        i = 0
        para = []

        def flush():
            if para:
                self.p(" ".join(x.strip() for x in para))
                para.clear()

        while i < len(lines):
            ln = lines[i]
            if ln.strip().startswith("```"):
                flush()
                i += 1
                buf = []
                while i < len(lines) and not lines[i].strip().startswith("```"):
                    buf.append(lines[i])
                    i += 1
                self.code("\n".join(buf))
                i += 1
                continue
            m = re.match(r"^(#{1,6})\s+(.*)", ln)
            if m:
                flush()
                self.h(min(len(m.group(1)) + base_level - 1, 4), m.group(2), toc=False)
                i += 1
                continue
            if ln.strip().startswith("|"):
                flush()
                rows = []
                while i < len(lines) and lines[i].strip().startswith("|"):
                    cells = [c.strip() for c in lines[i].strip().strip("|").split("|")]
                    if not all(re.match(r"^:?-{2,}:?$", c) for c in cells if c):
                        rows.append(cells)
                    i += 1
                self.table(rows)
                continue
            m = re.match(r"^(\s*)([-*+]|\d+\.)\s+(.*)", ln)
            if m:
                flush()
                indent = len(m.group(1).replace("\t", "  ")) // 2
                text = m.group(3)
                i += 1
                # líneas siguientes más sangradas que no son otro punto: continuación
                while i < len(lines) and lines[i].strip() and not re.match(r"^\s*([-*+]|\d+\.)\s+", lines[i]) \
                        and not lines[i].strip().startswith(("|", "#", "```")) and lines[i].startswith(" "):
                    text += " " + lines[i].strip()
                    i += 1
                bullet = "•" if m.group(2) in "-*+" else m.group(2)
                self.story.append(Paragraph(inline(text), S["li%d" % min(indent + 1, 6)], bulletText=bullet))
                continue
            if ln.strip() in ("---", "***"):
                flush()
                self.story.append(Spacer(1, 6))
                i += 1
                continue
            if not ln.strip():
                flush()
                i += 1
                continue
            if ln.startswith(">"):
                flush()
                self.p("<i>%s</i>" % ln.lstrip("> "))
                i += 1
                continue
            para.append(ln)
            i += 1
        flush()


class Manual(SimpleDocTemplate):
    def afterFlowable(self, f):
        t = getattr(f, "_toc", None)
        if t:
            key = "k%d" % id(f)
            self.canv.bookmarkPage(key)
            self.notify("TOCEntry", (t[0] - 1, esc(t[1]), self.page, key))
            self.canv.addOutlineEntry(t[1], key, level=t[0] - 1, closed=t[0] > 1)


def footer(canv, doc):
    canv.saveState()
    canv.setFont("Sans", 7.5)
    canv.setFillColor(SOFT)
    canv.drawString(1.6 * cm, 1.0 * cm, "Supervival · Manual técnico · Lost Anarchy Games")
    canv.drawRightString(A4[0] - 1.6 * cm, 1.0 * cm, "Página %d" % doc.page)
    canv.restoreState()


def read(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        return f.read()


def jload(name):
    with open(os.path.join(ROOT, "data", name), encoding="utf-8") as f:
        return json.load(f)


def short(v, n=70):
    s = json.dumps(v, ensure_ascii=False)
    return s if len(s) <= n else s[:n - 1] + "…"


# ------------------------------------------------------------------ referencia del código
FUNC_RE = re.compile(r"^(static\s+)?func\s+([A-Za-z_0-9]+)\s*\((.*?)\)\s*(->\s*[^:]+)?:")


def parse_gd(path):
    """Para qué sirve el script, señales, constantes/variables comentadas y funciones con sus ## de encima."""
    lines = read(path).split("\n")
    info = {"head": [], "class": "", "extends": "", "signals": [], "vars": [], "consts": [], "funcs": []}
    doc = []
    in_head = True
    for idx, ln in enumerate(lines):
        s = ln.strip()
        if s.startswith("class_name"):
            info["class"] = s.split()[1]
            continue
        if s.startswith("extends"):
            info["extends"] = s.split()[1]
            continue
        if in_head and s.startswith("##"):
            info["head"].append(s[2:].strip())
            continue
        if s and not s.startswith("##"):
            in_head = False if info["head"] or not s.startswith(("extends", "class_name")) else in_head
        if ln.startswith("##"):
            doc.append(s[2:].strip())
            continue
        if ln.startswith("signal "):
            info["signals"].append(s[len("signal "):])
        elif ln.startswith("var ") and ("#" in ln or doc):
            name = re.match(r"var\s+([A-Za-z_0-9]+)", ln).group(1)
            com = ln.split("#", 1)[1].strip() if "#" in ln else ""
            info["vars"].append((name, " ".join(doc + ([com] if com else []))))
        elif ln.startswith("const ") and ("#" in ln or doc):
            name = re.match(r"const\s+([A-Za-z_0-9]+)", ln).group(1)
            com = ln.split("#", 1)[1].strip() if "#" in ln else ""
            info["consts"].append((name, " ".join(doc + ([com] if com else []))))
        else:
            m = FUNC_RE.match(ln)
            if m:
                sig = "%sfunc %s(%s)%s" % (m.group(1) or "", m.group(2), m.group(3), (" " + m.group(4).strip()) if m.group(4) else "")
                info["funcs"].append((sig, " ".join(doc)))
        if not ln.startswith("##"):
            doc = []
    return info


def code_reference(d):
    groups = [("scripts/autoload", "Autoloads (siempre cargados)"), ("scripts/world", "Mundo (scripts/world)"),
              ("scripts/ui", "Interfaz (scripts/ui)")]
    for folder, title in groups:
        d.h(2, title)
        for path in sorted(glob.glob(os.path.join(ROOT, folder, "*.gd"))):
            rel = os.path.relpath(path, ROOT)
            info = parse_gd(rel)
            nlines = len(read(rel).split("\n"))
            d.h(3, "%s (%d líneas)" % (os.path.basename(rel), nlines))
            meta = []
            if info["class"]:
                meta.append("class_name **%s**" % info["class"])
            if info["extends"]:
                meta.append("extends `%s`" % info["extends"])
            d.p(" · ".join(meta + ["`%s`" % rel]), "small")
            if info["head"]:
                d.p(" ".join(info["head"]))
            if info["signals"]:
                d.p("**Señales:** " + ", ".join("`%s`" % s for s in info["signals"]))
            if info["consts"]:
                d.h(4, "Constantes", toc=False)
                for n, c in info["consts"]:
                    d.story.append(Paragraph(inline("`%s` — %s" % (n, c)), S["li1"], bulletText="•"))
            if info["vars"]:
                d.h(4, "Variables", toc=False)
                for n, c in info["vars"]:
                    d.story.append(Paragraph(inline("`%s` — %s" % (n, c)), S["li1"], bulletText="•"))
            if info["funcs"]:
                d.h(4, "Funciones (%d)" % len(info["funcs"]), toc=False)
                for sig, c in info["funcs"]:
                    block = [Paragraph(esc(sig), S["func"])]
                    if c:
                        block.append(Paragraph(inline(c), S["funcdoc"]))
                    d.story.append(KeepTogether(block))


# ------------------------------------------------------------------ referencia de datos
DATA_DOC = {
    "items.json": "Todos los objetos. Clave = id. `type`: material, food, drink, tool, weapon, wear, ammo, quest, storage, "
                  "trap, map_piece, consumable… `stack`, `weight` (obligatorio, hay test), `desc`. Herramientas y armas: "
                  "`dur`, `damage`, `power`/`tool` y, a distancia, `ranged`, `ammo`, `mag`, `reload`, `rate`, `range`. "
                  "Ropa: `slot`, `model`, `defense`. Comida: `food`, `water`, `heal`, `spoil`, `empty`.",
    "recipes.json": "Lista de recetas. `id`, `result`, `qty`, `cost` {objeto: n}, `station` (\"\" = a mano), `level` "
                    "(nivel de la estación), `time` (segundos reales; 0 = al momento, comercio), `unlock` (nivel de jugador), "
                    "`cat` (pestaña), y en comerciantes `trust` / `trust_gain`.",
    "stations.json": "Estaciones y muebles construibles. `name`, `desc`, `levels` [{cost, storage?}], `phases` (obras), "
                     "`burns`/`fuel`/`fuel_max`/`fuel_speed` (fuego propio), `power` (generador), `storage` (huecos), `item` "
                     "(mueble que se coloca desde la mochila), `trader` + `town` (puestos de comerciante), `unlock`.",
    "structures.json": "Piezas del refugio por tiers (madera → piedra → metal): coste, vida, malla.",
    "resources.json": "Recursos recolectables (árbol, pino, rocas, vetas, arbustos…): `yield`, `qty`, `hp`, `tool`, "
                      "`hand_ok`, `respawn`, `radius`, `pick` (ground|waist).",
    "creatures.json": "Criaturas: `hp`, `damage`, `speed`, `behavior` (aggressive/neutral/passive), `drops`, `armor`, `xp`, "
                      "aspecto. Infectados y animales.",
    "containers.json": "Contenedores registrables (coches, cofres, muebles de casas, militares…): `slots`, `loot` "
                       "[[id, prob, min, max]], `size`, `fixed`, `keep` (baúl propio que no caduca).",
    "maps.json": "Zonas jugables: `name`, `size`, `seed`, `spawn`, `base_half` (refugio), `resources`, `creatures` "
                 "(grupos, `respawn`), `night`, `prefabs`, `houses`, `stations`, `settlement`, `camp`, `water`, `piece`, "
                 "`key_item`, `unlock`.",
    "routes.json": "Tramos a pie entre zonas: `from`, `to`, `name`, `length`, `pois` (puntos de interés), `resources`, "
                   "`creatures`, decorado.",
    "world_map.json": "Lugares del mapa en papel: `name`, `pos` (0-1 del mapa entero), `level` (color), `desc`, `piece`.",
    "missions.json": "Misiones de los poblados (ver docs/misiones.md).",
    "levels.json": "Curva de experiencia, recompensas por nivel y valores de experiencia por acción.",
    "balance.json": "Números de equilibrio que lee `DB.bal(clave, por_defecto)`.",
    "info.json": "Redes sociales, soporte y textos legales de Ajustes.",
}


def data_schema(d, name, data):
    d.h(2, name)
    d.p(DATA_DOC.get(name, ""))
    if isinstance(data, dict):
        entries = {k: v for k, v in data.items() if not k.startswith("_")}
        d.p("%d entradas." % len(entries), "small")
        if name == "balance.json":
            d.table([["Clave", "Valor"]] + [[k, short(v, 80)] for k, v in entries.items()], [0.45, 0.55])
            return
        dicts = [v for v in entries.values() if isinstance(v, dict)]
        if dicts:
            keys = {}
            for v in dicts:
                for k, val in v.items():
                    keys.setdefault(k, [0, val])
                    keys[k][0] += 1
            rows = [["Campo", "En cuántas", "Ejemplo"]]
            for k, (n, ex) in sorted(keys.items(), key=lambda kv: -kv[1][0]):
                rows.append([k, "%d/%d" % (n, len(dicts)), short(ex, 90)])
            d.table(rows, [0.22, 0.12, 0.66])
            first_key = next(iter(entries))
            ex = json.dumps({first_key: entries[first_key]}, ensure_ascii=False, indent=1)
            exl = ex.split("\n")
            d.p("Ejemplo (`%s`)%s:" % (first_key, ", recortado" if len(exl) > 70 else ""), "small")
            d.code("\n".join(exl[:70]))
    elif isinstance(data, list):
        d.p("%d entradas." % len(data), "small")
        keys = {}
        for v in data:
            for k, val in v.items():
                keys.setdefault(k, [0, val])
                keys[k][0] += 1
        rows = [["Campo", "En cuántas", "Ejemplo"]]
        for k, (n, ex) in sorted(keys.items(), key=lambda kv: -kv[1][0]):
            rows.append([k, "%d/%d" % (n, len(data)), short(ex, 90)])
        d.table(rows, [0.22, 0.12, 0.66])


def content_tables(d):
    items = jload("items.json")
    names = {k: v.get("name", k) for k, v in items.items() if isinstance(v, dict)}
    d.h(2, "Objetos (%d)" % len(names))
    rows = [["id", "Nombre", "Tipo", "Peso", "Montón", "Datos clave"]]
    for k, v in items.items():
        if not isinstance(v, dict):
            continue
        extra = {kk: vv for kk, vv in v.items() if kk in ("damage", "dur", "food", "water", "heal", "slot", "defense",
                                                           "ammo", "mag", "range", "spoil", "tool", "power")}
        rows.append([k, v.get("name", ""), v.get("type", ""), v.get("weight", ""), v.get("stack", ""), short(extra, 60) if extra else ""])
    d.table(rows, [0.17, 0.18, 0.13, 0.06, 0.08, 0.38])

    recipes = jload("recipes.json")
    d.h(2, "Recetas (%d)" % len(recipes))
    rows = [["id", "Resultado", "Estación", "Nv", "Coste", "Tiempo", "Desbloq."]]
    for r in recipes:
        cost = ", ".join("%s %s" % (names.get(k, k), n) for k, n in r.get("cost", {}).items())
        rows.append([r["id"], "%s ×%s" % (names.get(r["result"], r["result"]), r.get("qty", 1)),
                     r.get("station", "") or "a mano", r.get("level", ""), cost, r.get("time", ""), r.get("unlock", "")])
    d.table(rows, [0.17, 0.17, 0.13, 0.04, 0.33, 0.07, 0.09])

    stations = jload("stations.json")
    d.h(2, "Estaciones y muebles (%d)" % len([k for k in stations if not k.startswith("_")]))
    rows = [["id", "Nombre", "Niveles", "Coste nivel 1", "Especial"]]
    for k, v in stations.items():
        if not isinstance(v, dict):
            continue
        lv = v.get("levels", [])
        sp = [x for x in ("burns", "power", "trader", "storage", "item", "phases") if x in v]
        rows.append([k, v.get("name", ""), len(lv), short(lv[0].get("cost", {}) if lv else {}, 50), ", ".join(sp)])
    d.table(rows, [0.18, 0.2, 0.08, 0.34, 0.2])

    maps = jload("maps.json")
    d.h(2, "Zonas (%d)" % len(maps))
    rows = [["id", "Nombre", "Tamaño", "Recursos", "Criaturas", "Especial"]]
    for k, v in maps.items():
        cr = ", ".join("%s×%s" % (g.get("type", g.get("id", "?")), g.get("count", "")) for g in v.get("creatures", []) if isinstance(g, dict))
        sp = [x for x in ("base_half", "settlement", "camp", "houses", "stations", "water", "key_item") if x in v]
        rows.append([k, v.get("name", ""), v.get("size", ""), short(v.get("resources", {}), 60), cr, ", ".join(sp)])
    d.table(rows, [0.1, 0.14, 0.07, 0.32, 0.22, 0.15])

    creatures = jload("creatures.json")
    d.h(2, "Criaturas (%d)" % len(creatures))
    rows = [["id", "Nombre", "Vida", "Daño", "Velocidad", "Comportamiento", "Botín"]]
    for k, v in creatures.items():
        if not isinstance(v, dict):
            continue
        rows.append([k, v.get("name", ""), v.get("hp", ""), v.get("damage", ""), v.get("speed", ""),
                     v.get("behavior", ""), short(v.get("drops", v.get("loot", "")), 50)])
    d.table(rows, [0.12, 0.14, 0.07, 0.07, 0.09, 0.13, 0.38])

    routes = jload("routes.json")
    d.h(2, "Caminos (%d)" % len(routes))
    rows = [["id", "Nombre", "De → a", "Largo", "Puntos de interés"]]
    for k, v in routes.items():
        pois = [p if isinstance(p, str) else p.get("type", "") for p in v.get("pois", [])]
        rows.append([k, v.get("name", ""), "%s → %s" % (v.get("from"), v.get("to")), v.get("length", ""), ", ".join(pois)])
    d.table(rows, [0.22, 0.22, 0.2, 0.08, 0.28])

    missions = jload("missions.json")
    d.h(2, "Misiones (%d)" % len([k for k in missions if not k.startswith("_")]))
    rows = [["id", "Título", "Quién", "Tipo", "Pide", "Recompensa", "Conf.", "Mín."]]
    for k, v in missions.items():
        if k.startswith("_"):
            continue
        pide = names.get(v.get("item", ""), "") if v["type"] == "fetch" else ", ".join("%s %s" % (names.get(a, a), n) for a, n in v.get("items", {}).items())
        rw = ", ".join("%s %s" % (names.get(a, a), n) for a, n in v.get("reward", {}).items())
        rows.append([k, v["title"], v.get("giver", "(aviso)"), v["type"], pide, rw, v.get("trust", ""), v.get("min_trust", "")])
    d.table(rows, [0.17, 0.17, 0.08, 0.07, 0.17, 0.22, 0.06, 0.06])


# ------------------------------------------------------------------ tests
def tests_section(d):
    src = read("tests/test_runner.gd")
    funcs = re.findall(r"^func (test_[a-z0-9_]+)\(", src, re.M)
    d.p("El banco de pruebas está en `tests/test_runner.gd` (%d líneas). `_ready()` llama a cada `test_*` en orden; "
        "`check(cond, texto)` apunta «OK» o «FAIL» y al final el proceso sale con código 1 si algo falló, así que "
        "GitHub Actions no publica el APK. Hay %d comprobaciones." % (len(src.split("\n")), src.count("check(")))
    rows = [["Test", "Comprobaciones", "Qué cubre (primeros textos de sus check)"]]
    bodies = re.split(r"^func ", src, flags=re.M)
    for b in bodies:
        m = re.match(r"(test_[a-z0-9_]+)\(", b)
        if not m:
            continue
        checks = re.findall(r'check\([^\n]*?,\s*"([^"]+)"', b)
        rows.append([m.group(1), b.count("check("), "; ".join(checks[:6]) + ("…" if len(checks) > 6 else "")])
    d.table(rows, [0.2, 0.1, 0.7])


# ------------------------------------------------------------------ texto escrito a mano
ARQUITECTURA = r"""
## Qué es Supervival

Supervival es un juego de supervivencia para Android con las **mecánicas de Last Day on Earth** (recolectar, fabricar, construir un refugio, explorar zonas con infectados, volver más fuerte) pero con **diseño, nombres, iconos y arte propios**: no se copia nada de la interfaz, nombres ni iconos del original. Estudio: **Lost Anarchy Games**.

- Motor: **Godot 4.4.1**, lenguaje **GDScript**, renderer **GL Compatibility** (OpenGL ES 3 en el móvil).
- Todo se construye **por código**: no hay escenas hechas a mano salvo `scenes/main.tscn`, que solo carga `scripts/world/world.gd`. Modelos 3D low poly, interfaz e iconos se generan con scripts.
- Todo el **contenido** está en `data/*.json`: añadir un objeto, receta, estación, criatura, zona o misión casi nunca necesita código.
- Idioma del juego, de los textos y de los comentarios del código: **español**.
- El autor trabaja **solo desde un móvil Android**, sin editor. Cada cambio se prueba instalando el APK que compila GitHub Actions y publica en Releases.

## Estado actual (resumen)

Jugable de principio a fin en las partes I y II del mapa:

- Refugio con construcción en cuadrícula (madera/piedra/metal), estaciones con tiempo real, almacenaje y cofres.
- Supervivencia: hambre, sed, vida, veneno, aguante, frío/lluvia, día y noche con el reloj real, caducidad de la comida.
- Superviviente creado por el jugador (modelo con esqueleto, ropa con defensa y desgaste, físico que sube jugando, gimnasio).
- Inventario por casillas con peso, mochilas, equipo, reparación.
- Combate cuerpo a cuerpo y a distancia (arcos, ballestas, armas de fuego con munición, casquillos reciclables, encasquillado y durabilidad), sigilo y golpe por sorpresa, esquivar, trampas, molotov.
- Mapa en papel que crece con los trozos (I, II, III); viaje rápido con energía o ir andando por caminos generados.
- Zonas: Refugio, La Arboleda, El Pedregal, Pinar del Cuervo, Cantera del Tajo, La Atalaya (poblado), Base Centinela (militar), Marismas del Guadal (agua honda y traje de buzo).
- La Atalaya: empalizada con arqueros (arcos y ballestas, sin armas de fuego), vecinos trabajando, casas de madera con muebles registrables, baúl propio, casa grande de dos plantas con la jefa y los defensores, mercado con la **Moneda de La Atalaya**, confianza, misiones (ir a buscar / traer) con ventana de diálogo con retrato y apartado «Misiones» en el mapa.
- Niveles y experiencia con desbloqueos, sonido sintetizado, ajustes completos (gráficos, audio, desarrollo), registro de errores y vigilante de cuelgues.

Pendiente según la hoja de ruta: parte III del mapa, más enemigos y eventos, búnker/granja/vehículos/mascota, online (Firebase), monetización y publicación en Google Play (ver la hoja de ruta más adelante).

## Árbol del repositorio

```
supervival-game/
  project.godot            autoloads DB, GS, SFX; renderer gl_compatibility; msaa_3d=0; interpolación física
  scenes/main.tscn         única escena: carga scripts/world/world.gd
  scripts/autoload/        game_data.gd (DB), game_state.gd (GS), sfx.gd (SFX)
  scripts/world/           mundo, jugador, criaturas, construcción, estaciones, modelos, caminos, poblados
  scripts/ui/              HUD, pantallas (inventario, fabricar, estaciones, ajustes, creación), joystick
  data/*.json              todo el contenido y el equilibrio
  assets/icons/            iconos de objetos (items/), interfaz (ui/), estaciones, recetas, minimapa, mapa
  assets/characters/       textura del superviviente y animaciones horneadas (animaciones.res)
  assets/audio/            WAV sintetizados con tools/sonidos/generar.py
  assets/ui/               mapa en papel por piezas (mapa_piezas_1..3.jpg)
  docs/                    diseño y documentación (este manual se genera aquí)
  tests/test_runner.gd     banco de pruebas que se ejecuta antes de cada compilación
  tools/                   capturas, iconos, mapa, animaciones, partida larga, este manual
  third_party/ual/         Universal Animation Library (Quaternius, CC0)
  android/                 clave de pruebas para firmar el APK
  .github/workflows/android.yml   importa, prueba, exporta y publica el APK
```

## Cómo arranca y cómo se organiza en ejecución

1. Godot carga los **autoloads** en este orden: `DB` (lee todos los JSON), `GS` (estado del jugador, empieza con `new_game()` y arranca el hilo vigilante), `SFX` (sonidos y ajustes guardados).
2. Se abre `scenes/main.tscn` → `world.gd._ready()`:
   - `GS.load_game()` lee `user://save.json` y devuelve el estado de la zona actual (`GS.current_map`).
   - Si `current_map` es un id de `routes.json`, la zona es un **camino** (pasillo generado con `RouteBuilder.build`); si no, una **zona** de `maps.json`.
   - Construye el entorno (suelo, luz, cielo, agua), el **HUD** (`hud.gd`, un `CanvasLayer`), el **jugador**, el minimapa, la **base** si la zona tiene `base_half`, los edificios/poblados (`_spawn_prefabs`: casas, `Settlement.build`, `Settlement.build_camp`, puestos), recursos y criaturas, y repone lo guardado (`_load_world`).
   - Coloca los objetos de las misiones activas (`spawn_mission_items`) y suelta en una bolsa lo pendiente (`GS.pending_drop`).
3. Cada fotograma, `world._process(delta)`:
   - `GS.tick(delta)` (hambre, sed, veneno, caducidad, energía de viaje).
   - Copia el joystick al jugador, actualiza la cámara (sigue `player.get_global_transform_interpolated()`), el reloj de día/noche, las casas (tejados y plantas), el agua, el borde de zona y la altura del suelo (`floor_y`: cimientos del refugio o escalera de la casa de dos plantas).
   - Busca el objetivo de la acción (`find_target`) y pone el texto del botón de acción.
   - Guarda en menos de 3 s si cambió la mochila (`_dirty`).
4. El jugador (`player.gd`, `CharacterBody3D`) se mueve en `_physics_process`, con interpolación física activada (se ve suave aunque la pantalla vaya a otra frecuencia).
5. **Cambiar de zona** (`world._change_zone()`): enseña «Cargando…», guarda y recarga la escena entera con el nuevo `GS.current_map`. Toda la zona se reconstruye desde los datos y lo guardado.

## Autoloads: quién guarda qué

- **DB** (`game_data.gd`): solo lectura. Diccionarios `items`, `recipes`, `resources`, `creatures`, `stations`, `structures`, `containers`, `maps`, `routes`, `world_map`, `levels`, `missions`, `info`, `balance`. Ayudas: `item(id)`, `item_name`, `item_icon` (prefiere PNG), `ui_icon`, `bal(clave, defecto)`, `recipes_for(estación)`, desbloqueos por nivel, costes de viaje, `weight`.
- **GS** (`game_state.gd`): estado de la partida y lógica pura (sin nodos):
  - casillas (`slots`), mano, salud, comida, agua, ropa (`worn`), físico, nivel y experiencia;
  - zona actual, piezas del mapa, energía de viaje, confianza, misiones, botín de casas (`route_loot`), muertes de criaturas (`dead_until`);
  - funciones de inventario (`add_item`, `count`, `pay`, `has_cost`, `craft`), armas (`mag`, `reload_hand`, `use_round`), misiones, guardado (`to_dict`/`from_dict`, `save_game`/`load_game`);
  - registro (`trace`) y vigilante de cuelgues (`mark`, hilo `_watch`).
  - Señales: `inventory_changed`, `stats_changed`, `message`, `died`, `look_changed`, `xp_gained`, `leveled_up`.
- **SFX** (`sfx.gd`): reproduce WAV (`SFX.play("golpe", volumen_db, variación)`) y guarda los ajustes (`SFX.settings`, valores por defecto en `SFX.DEFAULTS`: volúmenes, gráficos, controles, zoom, minimapa, desarrollo…).

## Guardado

- Un único `user://save.json`: `GS.to_dict()` (jugador) + `maps` (estado de cada zona: estructuras del refugio, estaciones con su trabajo en curso, bolsas, trampas, cofres) + `current_map`.
- Se guarda en menos de 3 s tras cada cambio de mochila, al cambiar de zona y al perder el foco (Android puede cerrar la app sin avisar con PAUSED).
- Las estaciones trabajan con el **reloj real** (`GS.now()`): siguen fabricando con el juego cerrado. La reaparición de criaturas (`dead_until`) y la energía de viaje también.
- Al abrir el juego siempre se empieza en el refugio (la zona en la que estabas queda guardada).
- Compatibilidad: los ids no se cambian aunque cambie el nombre visible (p. ej. `vale_atalaya` = «Moneda de La Atalaya»).

## Interfaz

- `hud.gd` es el centro: barras, botones (acción, agachar, esquivar, mochila, fabricar, mapa, construir, ajustes), minimapa, mensajes, reloj, munición, misiones en curso y todas las ventanas.
- Ventanas: inventario (`inventory_screen.gd`), fabricar (`craft_screen.gd`), estación/cofre (`station_screen.gd`), mapa (en `hud.gd`), ficha de misión, diálogo con retrato, niveles, gimnasio, ajustes (`settings_screen.gd`), creación de personaje (`character_creator.gd`).
- Regla: con cualquier ventana abierta (`hud.any_panel_open()`) se esconden joystick y botones y no hay acción; el botón Atrás de Android cierra la ventana. Hay que añadir cada ventana nueva a las tres listas de `close_panels`, `any_panel_open` y `_process` de `hud.gd`.
- Pantalla de diseño 1280×720 con `stretch canvas_items/expand`. Posiciones fijas (no usar `HFlowContainer`: se sospechó de cuelgues en el móvil). Listas con dedo: arrastrar desplaza (`station_screen._input`).

## Rendimiento y estabilidad (lecciones del móvil del usuario)

- Adreno 735: la imagen se congelaba (el juego seguía y se oía). Causa: **MSAA**. En el móvil con OpenGL el MSAA va siempre apagado: `GS.msaa(...)` en todos los viewports y `msaa_3d=0` en project.godot. Hay un ajuste experimental de motor VULKAN (escribe `user://override.cfg`).
- Mallas: los decorados se juntan con `Builder.merge` (una malla por material) y lo repetido en MultiMesh. Tejados y plantas altas van aparte (meta `no_merge`) para poder esconderlos.
- Vigilante: `GS.mark(GS.STEP_*)` en cada parte del bucle; tirones ≥0,7 s y cuelgues de 4 s se apuntan en el registro (Ajustes → Registro de errores) y la partida con cuelgue se copia a `user://logs/cuelgue.txt`.
- Partida larga simulada: `godot --headless --fixed-fps 60 res://tools/soak.tscn -- <mapa> <minutos>`.
"""

FLUJO = r"""
## Reglas del proyecto (obligatorias)

1. El usuario trabaja **solo desde Android**: cada cambio tiene que poder probarse con el APK de Releases.
2. Contenido en `data/*.json`; antes de escribir código para un objeto o receta, mirar si basta con datos.
3. Español en el juego y en los comentarios. No copiar nombres, iconos ni interfaz de Last Day on Earth.
4. Antes de cada push, en local:
   - `godot --headless --import`
   - `godot --headless res://tests/test_runner.tscn` → tiene que salir con código 0; revisar también que no haya líneas `FAIL` ni `SCRIPT ERROR`.
5. Cada mecánica nueva lleva sus tests en `tests/test_runner.gd`.
6. Iconos: recortados de los diseños del usuario (`docs/diseno_*.jpg`) con `tools/iconos/recortar.py`; los objetos sin lámina se **modelan en 3D** con el mismo estilo (`tools/item_render.tscn` + `recortar.py --contorno`), nunca dibujos planos.
7. Tests y capturas fijan `GS.testing = true`, `GS.forced_hour = 12.0` y `GS.forced_rain = 0`.

## Ciclo de un cambio

1. Leer `CLAUDE.md` (notas por sistema) y el doc del área (`docs/*.md`).
2. Cambiar datos y/o código. GDScript con tipos: si el valor viene de un `Variant` hay que declarar el tipo (`var x: float = ...`), porque los avisos se tratan como errores (p. ej. «Cannot infer the type»). No usar `len` como nombre de variable.
3. Añadir/ajustar tests. Ejecutar la importación y los tests.
4. Revisar con capturas (Xvfb + llvmpipe, ~5 fps):
   `xvfb-run -a -s "-screen 0 1280x720x24" godot --audio-driver Dummy --rendering-driver opengl3 res://tools/<herramienta>.tscn -- <carpeta> [args]`
5. Commit en español con descripción y push a `main`: `git push origin HEAD:main`.
6. GitHub Actions (`.github/workflows/android.yml`, ~5 min): instala Godot 4.4.1 y las plantillas, importa, **ejecuta los tests**, exporta el APK firmado con `android/testing.keystore` y lo publica como Release `build-N` (versión `0.1.N`) con el archivo `Supervival.apk`.
7. Descargar el APK (`gh api -H "Accept: application/octet-stream" repos/<dueño>/<repo>/releases/assets/<id>`) y pasárselo al usuario, o que lo baje de Releases → latest.

## Herramientas (tools/)

| Herramienta | Para qué |
|---|---|
| `screens.tscn` | Capturas generales de la interfaz |
| `zone_shots.tscn -- <dir> <mapa> [x,z(,y) …]` | Vista de una zona desde arriba, llegada, el jugador en puntos dados, puestos, arqueros, vecino, diálogo |
| `propuestas_mision.tscn -- <dir>` | Mapa con misiones, ficha de misión y diálogo con retrato |
| `route_shots.tscn`, `fase1_shots.tscn` | Caminos y mapa por piezas |
| `character_sheet.tscn -- <dir> ref / clips / chop / pickup / aim` | Revisar el personaje y sus animaciones |
| `gun_shots.tscn` | Armas en la mano |
| `item_render.tscn -- <dir> [id…]` | Iconos 3D de objetos sin lámina (luego `recortar.py --contorno`) |
| `station_icons.tscn`, `station_shots.tscn`, `station_screen_shot.tscn`, `craft_shot.tscn`, `settings_shot.tscn`, `level_shots.tscn`, `minimap_shot.tscn`, `night_shots.tscn`, `survivor_shots.tscn`, `walk_shots.tscn`, `icon_shot.tscn`, `clean_shot.tscn` | Capturas de cada pantalla o sistema |
| `soak.tscn -- <mapa> <minutos>` | Partida larga simulada (fugas y tirones) |
| `bake_anims.gd` | Pasa la Universal Animation Library a nuestras articulaciones → `assets/characters/animaciones.res` |
| `iconos/*.py` | Recortes de iconos (objetos, recetas, estaciones, minimapa, personaje) y SVG de respaldo |
| `mapa/mapa.py` | Dibuja el mapa en papel por código (piezas I–III) |
| `sonidos/generar.py` | Sintetiza los WAV con numpy |
| `fabricacion.py` | Regenera `docs/fabricacion.md` desde `recipes.json` |
| `manual/generar_manual.py` | Este manual |
"""

GUIAS = r"""
## Añadir un objeto

1. Entrada en `data/items.json` con `name`, `type`, `stack`, **`weight`** (un test lo exige) y `desc`.
2. Icono: `assets/icons/items/<id>.png` (recorte del diseño del usuario) o modelo 3D en `tools/item_render.gd` (función `_<id>()` que devuelve el tamaño de cámara; añadir el id a `IDS`), renderizar y pasar `recortar.py --contorno`. Hay un test «todos los objetos tienen icono».
3. Dónde se consigue: receta, botín de contenedores (`containers.json`), drops de criaturas o recurso. El test de fuentes comprueba que cada ingrediente tenga alguna.
4. Regenerar `docs/fabricacion.md` si hay recetas (`python3 tools/fabricacion.py`).

## Añadir una receta

- Entrada en `data/recipes.json` con `id`, `result`, `qty`, `cost`, `station` ("" = a mano; a mano solo lo básico, hay test de ≤6 recetas), `level`, `time`, `unlock` y `cat` (pestaña).
- Si la estación tiene fuego propio (`burns`) o usa el generador (`power`), se gasta solo.
- Recetas de comerciante: `time: 0`, `trust` (confianza necesaria) y `trust_gain`.

## Añadir una estación o un mueble

1. `data/stations.json`: `name`, `desc`, `levels` (coste por nivel; `storage` si guarda cosas), `unlock`; opcional `phases` (obra por fases), `burns`/`fuel`/`fuel_max`/`fuel_speed`, `power`.
2. Modelo en `scripts/world/station_models.gd` (por id) e icono de cabecera en `assets/icons/estaciones/`.
3. Se construye desde Fabricar → «Estaciones». Los muebles de almacenaje son objetos `type: storage` con `place` y en stations.json llevan `item` (se colocan desde la mochila y al desmontar vuelven enteros).
4. Las mejoras de nivel aparecen en la pestaña «Mejorar» de su ventana.

## Añadir una pieza del refugio

`data/structures.json` (tiers madera/piedra/metal) y su malla en `builder.gd`. La cuadrícula es de 2 m: claves `"i,j"` para casillas y `"i,j,d"` para bordes (`base.gd`).

## Añadir una criatura

`data/creatures.json` (`hp`, `damage`, `speed`, `behavior` aggressive/neutral/passive, `drops`, aspecto) y un grupo en `maps.json` → `creatures` (`type`, `count`, opcional `respawn: [mín, máx]` en segundos reales). La lógica genérica está en `creature.gd`; los infectados con el modelo humano en `infected.gd`.

## Añadir una zona

1. Entrada en `data/maps.json` (`name`, `size`, `seed`, `spawn`, `resources`, `creatures`, `night`, `piece`, `unlock`…) y en `data/world_map.json` (`name`, `pos`, `level`, `desc`, `piece`).
2. Si se llega andando, un tramo en `data/routes.json` (`from`, `to`, `length`, `pois`…).
3. Dibujarla en el mapa en papel (`tools/mapa/mapa.py`) y regenerar `assets/ui/mapa_piezas_*.jpg`.
4. Fotos con `tools/zone_shots.tscn -- <dir> <mapa>`.

## Añadir casas con muebles registrables

- `RouteBuilder.LAYOUTS` define distribuciones: tamaño, puerta, tabiques, suelos, `furniture` (Marker3D con meta `tipo` = id de `containers.json`) y `props` (decoración).
- En una zona: `"houses": [[distribución, x, z, giro, pared, tejado], …]`; en un poblado: `settlement.houses`.
- Lo que queda en los muebles se recuerda un día (`GS.route_loot`); los contenedores con `keep` no caducan.
- Dos plantas: `"upper"` en la distribución (`h`, `stairs`, `walls`, `floor`, `furniture`, `props`).

## Añadir un vecino o un comerciante

- Vecino: `maps.json` → `settlement.npcs` con `id`, `name`, `role` (aspecto en `Npc.LOOKS`), `pos`, `rot`, `y` (planta), `work` (talk, sit, chop, smith, farm, cook, idle, patrol, carry con `path`), `weapon` y `missions`.
- Comerciante: estación con `trader: true` y `town`, colocada en `maps.json` → `stations`, con recetas `time: 0`.

## Añadir una misión

1. `data/missions.json`: `giver` (id del vecino), `town`, `type` (`fetch` o `bring`), `title`, `text`, `where`, `reward`, `trust`, `min_trust`, `repeat`, `map_pos`.
2. `fetch`: `item` (objeto `type: quest` con icono) y `place` (`{"route", "poi", "offset"}` o `{"map", "pos"}`). `bring`: `items`.
3. Añadir el id a `missions` del vecino en `maps.json`.
4. Todo lo demás es automático: la marca «!»/«?», el diálogo con retrato, el objeto con bengala, el apartado del mapa, la ficha y la entrega.

## Añadir un arma

`items.json` con los campos de `docs/armas.md` (cuerpo a cuerpo: `damage`, `dur`, `speed`, `reach`…; a distancia: `ranged`, `ammo`, `mag`, `reload`, `rate`, `range`, `pellets`, `noise`, `casing`, `eject`, `recover`), modelo en `weapon_models.gd` (lista MELEE o RANGED y su función), receta en `banco_armas` y sonido si hace falta (`tools/sonidos/generar.py`).

## Añadir ropa

Objeto `type: wear` con `slot` (cabeza, torso, piernas, pies, manos, espalda), `model` (clave de `CharacterModel.CLOTH`) y `defense`; receta en la mesa de costura.

## Añadir una ventana a la interfaz

Construirla en `hud.gd` (o en su propio script de `scripts/ui/`) con posiciones fijas, y añadirla a `close_panels`, `any_panel_open` y a las listas `panels`/`names` de `_process`. En los tests, pulsar botones con `boton.pressed.emit()`; los toques reales se envían en coordenadas de ventana (`get_tree().root.get_final_transform() * pos`).

## Añadir un sonido

Función en `tools/sonidos/generar.py` → WAV en `assets/audio/` → `SFX.play("nombre")`.

## Escribir un test

Función `test_algo()` en `tests/test_runner.gd`, llamada desde `_ready()`. Para cargar una zona: `GS.current_map = "<id>"` y `_new_world()`; para cambiar de zona conservando lo de memoria, el patrón `_reload_zone()`. El joystick pisa `player.move_input` cada fotograma: fijarlo en cada `physics_frame`. Tras fotogramas lentos (modelos 3D), esperar `process_frame`.
"""


def build():
    d = Doc()
    # portada
    sha = subprocess.run(["git", "-C", ROOT, "rev-parse", "--short", "HEAD"], capture_output=True, text=True).stdout.strip()
    nfiles = len(glob.glob(os.path.join(ROOT, "scripts", "*", "*.gd")))
    nlines = sum(len(read(os.path.relpath(p, ROOT)).split("\n")) for p in glob.glob(os.path.join(ROOT, "scripts", "*", "*.gd")))
    d.story += [Spacer(1, 5 * cm), Paragraph("Supervival", S["title"]), Spacer(1, 0.4 * cm),
                Paragraph("Manual técnico completo: arquitectura, funcionamiento y guías para hacer cada cosa", S["subtitle"]),
                Spacer(1, 1.2 * cm),
                Paragraph("Lost Anarchy Games · Godot 4.4.1 · GDScript · Android", S["subtitle"]),
                Spacer(1, 0.3 * cm),
                Paragraph("Generado el %s desde el commit %s · %d scripts (%d líneas) · %d archivos de datos"
                          % (date.today().strftime("%d/%m/%Y"), sha, nfiles, nlines, len(glob.glob(os.path.join(ROOT, "data", "*.json")))),
                          S["subtitle"]),
                Spacer(1, 2 * cm),
                Paragraph("Pensado para pasárselo a otra IA o a otra persona: con este documento y el repositorio "
                          "(github.com/sergiogamezpacheco-debug/Supervival-Game) se puede seguir el proyecto sin más contexto. "
                          "Se regenera con <font name='Mono'>python3 tools/manual/generar_manual.py</font>.", S["body"]),
                PageBreak()]
    toc = TableOfContents()
    toc.levelStyles = [ParagraphStyle("t1", fontName="Sans-B", fontSize=10, leading=14, leftIndent=0),
                       ParagraphStyle("t2", fontName="Sans", fontSize=9, leading=12, leftIndent=14),
                       ParagraphStyle("t3", fontName="Sans", fontSize=8, leading=10.5, leftIndent=28, textColor=SOFT)]
    d.story += [Paragraph("Índice", S["h1"]), toc, PageBreak()]

    d.h(1, "1. Visión general y arquitectura")
    d.markdown(ARQUITECTURA, base_level=1)
    d.story.append(PageBreak())

    d.h(1, "2. Flujo de trabajo y automatización")
    d.markdown(FLUJO, base_level=1)
    d.h(2, "El workflow de GitHub Actions")
    d.code(read(".github/workflows/android.yml"))
    d.h(2, "project.godot")
    d.code(read("project.godot"))
    d.story.append(PageBreak())

    d.h(1, "3. Guías paso a paso: cómo hacer cada cosa")
    d.markdown(GUIAS, base_level=1)
    d.story.append(PageBreak())

    d.h(1, "4. Notas técnicas por sistema (CLAUDE.md)")
    d.p("Es el archivo de instrucciones que lee la IA al empezar cada sesión: reglas y una nota por sistema con los "
        "nombres exactos de funciones y datos. Se reproduce tal cual.")
    d.markdown(read("CLAUDE.md"), base_level=2)
    d.story.append(PageBreak())

    d.h(1, "5. README y documentos de diseño (docs/)")
    d.h(2, "README.md")
    d.markdown(read("README.md"), base_level=3)
    order = ["hoja-de-ruta.md", "zonas.md", "mapa_y_caminos.md", "misiones.md", "armas.md", "niveles.md", "infectados.md",
             "estructuras.md", "materiales.md", "tienda.md", "fabricacion.md"]
    for name in order + sorted(set(os.path.basename(p) for p in glob.glob(os.path.join(ROOT, "docs", "*.md"))) - set(order)):
        if os.path.exists(os.path.join(ROOT, "docs", name)):
            d.h(2, "docs/" + name)
            d.markdown(read("docs/" + name), base_level=3)
    d.story.append(PageBreak())

    d.h(1, "6. Referencia del código")
    d.p("Generada leyendo los scripts: cabecera (comentarios ## del principio), señales, constantes y variables "
        "comentadas, y cada función con su firma y el comentario ## que tiene encima.")
    code_reference(d)
    d.story.append(PageBreak())

    d.h(1, "7. Referencia de los datos (data/*.json)")
    d.p("Esquema deducido de los propios archivos: cada campo, en cuántas entradas aparece y un ejemplo real. "
        "`DB` los carga al arrancar; los campos que empiezan por `_` son comentarios.")
    for path in sorted(glob.glob(os.path.join(ROOT, "data", "*.json"))):
        name = os.path.basename(path)
        data_schema(d, name, jload(name))
    d.story.append(PageBreak())

    d.h(1, "8. Contenido actual del juego")
    content_tables(d)
    d.story.append(PageBreak())

    d.h(1, "9. Tests")
    tests_section(d)

    doc = Manual(OUT, pagesize=A4, leftMargin=1.6 * cm, rightMargin=1.6 * cm, topMargin=1.5 * cm, bottomMargin=1.6 * cm,
                 title="Supervival · Manual técnico", author="Lost Anarchy Games")
    doc.multiBuild(d.story, onFirstPage=footer, onLaterPages=footer)
    print("manual:", OUT)


if __name__ == "__main__":
    build()
