#!/usr/bin/env python3
"""Simulación de progresión y repaso de balance (sin Godot).

Lee data/*.json y simula a un jugador que juega sesiones de 30 min: recoge, fabrica lo que
desbloquea, construye estaciones, mata infectados y hace misiones. Saca:
  - minutos (y sesiones) para llegar a cada nivel redondo,
  - cuándo se puede montar cada estación y fabricar cada objeto (nivel de la receta frente al
    nivel en que de verdad tienes sus materiales),
  - avisos: recetas que piden algo que se desbloquea después, objetos que nadie da,
    niveles sin nada nuevo, saltos de XP muy grandes, recetas de banco más bajas que el banco.
Escribe docs/balance.md.

  python3 tools/simular_progresion.py [--minutos-sesion 30]
"""
import json, math, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def load(name):
    with open(os.path.join(ROOT, "data", name + ".json"), encoding="utf-8") as f:
        d = json.load(f)
    if isinstance(d, dict):
        return {k: v for k, v in d.items() if not k.startswith("_")}
    return d


items, recipes, stations = load("items"), load("recipes"), load("stations")
levels, creatures, missions = load("levels"), load("creatures"), load("missions")
resources, containers, structures = load("resources"), load("containers"), load("structures")
curve = levels["curve"]
xpv = levels["xp"]
MAX = int(levels["max_level"])


def xp_step(lv):
    """XP para pasar del nivel lv al lv+1 (como GS / docs/niveles.md)."""
    x = curve["base"] + curve["mult"] * (lv - 1) ** curve["exp"]
    if (lv + 1) % 10 == 0:
        x *= curve.get("round_bonus", 1.0)
    return int(round(x / 5.0) * 5)


def craft_xp(r):
    t = float(r.get("time", 5))
    return max(1, min(int(t / 10.0 * xpv.get("craft_per_10s", 1)), int(xpv.get("craft_max", 15))))


RETIRED = {"caja_suministros"}   # ya no se fabrican (se conservan los que había en partidas guardadas)

# --------------------------------------------------------- fuentes de cada objeto
gathered = {}
for rid, r in resources.items():
    y = r.get("yield")
    if y:
        gathered.setdefault(y, []).append(rid)
dropped = set()
for c in creatures.values():
    for k in (c.get("loot") or {}):
        dropped.add(k)
for d in items.values():          # casquillos al disparar
    if d.get("casing"):
        dropped.add(d["casing"])
for sv in stations.values():      # granja: gallinero y colmena
    for k in list((sv.get("farm") or {}).get("make", {})) + list((sv.get("farm") or {}).get("bonus", {})):
        dropped.add(k)
for m in missions.values():       # objetos de misión que se recogen
    if m.get("item"):
        dropped.add(m["item"])
manual = {k for k, d in items.items() if d.get("source")}   # "source": dicho a mano (pesca, desguace, comerciantes…)
looted = set()
for c in containers.values():
    for l in c.get("loot", []) + c.get("fixed", []):
        if isinstance(l, dict) and "id" in l:
            looted.add(l["id"])
for m in missions.values():
    for k in (m.get("reward") or {}):
        looted.add(k)
crafted = {}
for r in recipes:
    crafted.setdefault(r["result"], []).append(r)

st_unlock = {k: int(v.get("unlock", 1)) for k, v in stations.items()}
traders = {k for k, v in stations.items() if v.get("trader")}


def first_level(item, seen=None):
    """Nivel más bajo al que puedes tener el objeto (recogido o saqueado = 1; si no, su receta más barata)."""
    seen = seen or set()
    if item in gathered or item in looted or item in dropped or item in manual:
        return 1
    if item in seen:
        return 999
    seen = seen | {item}
    best = 999
    for r in crafted.get(item, []):
        st = r.get("station", "")
        if st in traders:
            best = min(best, 1)
            continue
        lv = int(r.get("unlock", 1))
        if st:
            lv = max(lv, st_unlock.get(st, 1))
        for k in r.get("cost", {}):
            lv = max(lv, first_level(k, seen))
        best = min(best, lv)
    return best


# --------------------------------------------------------------- simulación
def simulate(session_min=30):
    """Ritmo medio de un jugador: por minuto recoge ~6 golpes de recurso, fabrica ~1 receta corta,
    cada 3 min un infectado, cada sesión una zona nueva hasta agotarlas y una misión cada 2 sesiones."""
    gather_per_min = 6 * xpv.get("gather", 1) * 1.3
    craft_per_min = 0.8 * 3
    kill_per_min = (sum(c.get("xp", 10) for c in creatures.values()) / max(len(creatures), 1)) / 3.0
    build_per_session = xpv.get("build_station", 20) + 4 * xpv.get("build_piece", 2) + 2 * xpv.get("build_phase", 10)
    mission_xp = 40
    zones = 14
    per_min = gather_per_min + craft_per_min + kill_per_min
    lv, xp, minute, out = 1, 0.0, 0, {}
    session = 0
    while lv < MAX and minute < 60 * 400:
        minute += 1
        xp += per_min * (1.0 + 0.012 * lv)    # más nivel, mejores herramientas y zonas que dan más
        if minute % session_min == 0:
            session += 1
            xp += build_per_session * (1 + lv / 30.0)
            if session <= zones:
                xp += xpv.get("zone_first", 40)
            if session % 2 == 0:
                xp += mission_xp * (1 + lv / 25.0)
        while lv < MAX and xp >= xp_step(lv):
            xp -= xp_step(lv)
            lv += 1
            out[lv] = minute
    return out


def main():
    session = 30
    if "--minutos-sesion" in sys.argv:
        session = int(sys.argv[sys.argv.index("--minutos-sesion") + 1])
    reach = simulate(session)
    warn = []
    # 1. recetas que piden algo que no tendrás a su nivel
    for r in recipes:
        st = r.get("station", "")
        if st in traders:
            continue
        lv = int(r.get("unlock", 1))
        if st and st in st_unlock and lv < st_unlock[st]:
            warn.append(f"`{r['id']}` se desbloquea en el nivel {lv} pero su banco `{st}` en el {st_unlock[st]}")
        for k in r.get("cost", {}):
            fl = first_level(k)
            if fl > max(lv, st_unlock.get(st, 1)) and fl < 999:
                warn.append(f"`{r['id']}` (nivel {lv}) pide `{k}`, que no tienes hasta el nivel {fl}")
            elif fl >= 999:
                warn.append(f"`{r['id']}` pide `{k}` y nada lo da")
    # 2. objetos que no salen de ningún sitio
    for k, d in items.items():
        if d.get("type") in ("map_piece",) or k in RETIRED:
            continue
        if first_level(k) >= 999:
            warn.append(f"`{k}` ({d.get('name', k)}) no se consigue de ninguna forma")
    # 3. estaciones: coste de obra
    for sid, s in stations.items():
        if s.get("trader") or s.get("item"):
            continue
        cost = {}
        for ph in s.get("phases", []):
            for k, v in ph.get("cost", {}).items():
                cost[k] = cost.get(k, 0) + v
        for lv_ in s.get("levels", [])[:1]:
            for k, v in lv_.get("cost", {}).items():
                cost[k] = cost.get(k, 0) + v
        for k in cost:
            fl = first_level(k)
            if fl > st_unlock.get(sid, 1) and fl < 999:
                warn.append(f"la estación `{sid}` (nivel {st_unlock.get(sid, 1)}) pide `{k}`, que no tienes hasta el nivel {fl}")
    # 4. niveles sin nada nuevo
    unlocks = {}
    for r in recipes:
        if r.get("station", "") not in traders:
            unlocks.setdefault(int(r.get("unlock", 1)), []).append(r["id"])
    for sid, v in st_unlock.items():
        unlocks.setdefault(v, []).append("estación " + sid)
    empty = [lv for lv in range(2, 51) if lv not in unlocks]
    lines = ["# Balance y progresión (simulación)", "",
             "Generado con `python3 tools/simular_progresion.py` a partir de `data/*.json`. Jugador medio en sesiones de %d min:" % session,
             "recoge, fabrica, construye, mata algún infectado, descubre una zona por sesión y hace una misión cada dos.", "",
             "## Tiempo hasta cada nivel", "", "| Nivel | XP del paso | Minutos jugados | Sesiones |", "|---|---|---|---|"]
    for lv in [2, 5, 10, 15, 20, 25, 30, 40, 50, 60, 80, 100]:
        if lv in reach:
            lines.append(f"| {lv} | {xp_step(lv - 1)} | {reach[lv]} | {reach[lv] / session:.1f} |")
    lines += ["", "## Desbloqueos por nivel", "", "| Nivel | Novedades |", "|---|---|"]
    for lv in sorted(unlocks):
        if lv <= 50:
            names = unlocks[lv]
            lines.append(f"| {lv} | {len(names)}: {', '.join(names[:8])}{' …' if len(names) > 8 else ''} |")
    lines += ["", "Niveles del 2 al 50 sin nada nuevo: " + (", ".join(map(str, empty)) if empty else "ninguno") + ".", ""]
    # 5. reglas de fabricación (docs/fabricacion.md): cada objeto en un solo banco y tiempo según materiales
    rule = []
    where = {}
    for r in recipes:
        st = r.get("station", "") or "mano"
        if st in traders:
            continue
        where.setdefault(r["result"], set()).add(st)
    for k, sts in where.items():
        # cadena de producción: el banco mejorado hace lo mismo que el básico rindiendo más (aserradero > carpintería…)
        MEJORA = {"aserradero": "carpinteria", "fundicion": "horno"}
        sts = {s for s in sts if not (s in MEJORA.values() and any(MEJORA[m] == s and m in sts for m in MEJORA))}
        if len(sts) > 1 and not ({"recicladora", "mano", "hoguera"} & sts):
            rule.append(f"`{k}` se fabrica en varios bancos: {', '.join(sorted(sts))}")
    PROC = {"huerto", "compostadora", "hoguera", "cocina", "destileria", "recicladora", "horno", "secadero", "carpinteria"}
    for r in recipes:
        st = r.get("station", "")
        if not st or st in traders or st in PROC or "time" not in r:
            continue
        mats = sum(int(v) for v in r.get("cost", {}).values())
        exp = 5 + 3.0 * mats
        t = float(r["time"])
        if t < exp * 0.25 or t > exp * 4:
            rule.append(f"`{r['id']}` tarda {int(t)} s con {mats} materiales (lo normal: ~{int(exp)} s)")
    lines += ["## Reglas de fabricación", ""] + ([f"- {w}" for w in rule] if rule else ["Todo cumple."]) + [""]
    lines += ["## Avisos", ""] + ([f"- {w}" for w in sorted(set(warn))] if warn else ["Ninguno."]) + [""]
    with open(os.path.join(ROOT, "docs", "balance.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    print("\n".join(lines))
    return 0


if __name__ == "__main__":
    sys.exit(main())
