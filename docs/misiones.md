# La Atalaya: vecinos, misiones, baúl y moneda

## Moneda: vales de La Atalaya
- `vale_atalaya` es la moneda del poblado. Se gana vendiendo en los puestos (`puesto_mercader`,
  `puesto_armero`, recetas `vender_*` con `time 0`) y con las misiones.
- Se gasta comprando en esos mismos puestos (`comprar_*`). El género mejor pide confianza (`"trust"`).
- En La Atalaya no hay armas de fuego: el armero vende arcos, ballestas, flechas y virotes, nunca pistolas
  ni balas.

## Confianza
- `GS.trust["atalaya"]`, de 0 a 100. Sube al comerciar (`"trust_gain"`) y al cumplir misiones (`"trust"`).
- Algunas misiones y productos piden un mínimo de confianza (`"min_trust"` / `"trust"`).

## Vecinos (`maps.json` → `atalaya.settlement.npcs`)
- Formato: `{"id", "name", "role" (aspecto en Npc.LOOKS), "pos", "rot", "work", "missions"?, "path"?, "weapon"?}`.
- Trabajos (`"work"`):
  - `talk` (charla), `sit` (sentado), `chop` (hacha), `smith` (martillo), `farm` (huerto), `cook` (cocina),
    `idle` (de pie).
  - `patrol` y `carry` recorren su `path`.
- Los que tienen `missions` se pueden tocar con «Hablar». Sobre la cabeza llevan:
  - «!» amarillo cuando tienen una misión nueva;
  - «?» verde cuando ya llevas lo que pidieron.
- Casa grande de la guardia (`casa_lider`, 12 × 8): dentro están la jefa (`lider`) y tres defensores con
  arco o ballesta. Literas, mesa, chimenea y armero de arcos son solo decoración (`"props"` en
  `RouteBuilder.LAYOUTS`).
- Torres: arqueros con `arco_recurvo` o `ballesta` alternos (`Npc.weapon`). La ballesta hace ×1,5 de daño
  y carga ×1,6 más lenta.

## Casas
- Son de madera (`RouteBuilder.house(..., wood = true)`): tablones con juntas, postes y tejado de listones.
- Sus muebles (Marker3D con meta "tipo") se convierten en contenedores con botín. La clave es
  `atalaya|p<n>` y lo que dejes dentro se recuerda un día.
- Tu baúl (`baul_atalaya`, `"keep": true`) está en `settlement.storage` y guarda tus cosas para siempre
  (clave `atalaya|baul`).

## Misiones (`data/missions.json`)
- Campos: `giver`, `town`, `type`, `title`, `text`, `where`, `reward` (objetos, vales incluidos), `trust`,
  `min_trust` y `repeat` (segundos; 0 = una vez).
- Tipos:
  - `fetch` («ve a… y tráeme…»): `item` (objeto `type: quest`) y `place`. El sitio es un camino
    (`{"route", "poi", "offset"}`) o una zona (`{"map", "pos"}`).
  - `bring`: `items` que entregas de la mochila.
- Estados (`GS.mission_state`): `available`, `locked`, `active`, `ready`, `cooldown` y `done`.
- Con una misión `fetch` aceptada, al entrar en el sitio aparece un bulto con bengala
  (`world.spawn_mission_items`, grupo `mission_item`) que contiene el objeto. Si ya lo llevas, no sale.
- Ventana: `hud.open_dialog(npc)` muestra la confianza, la historia, lo que pide, dónde, la recompensa y los
  botones ACEPTAR y ENTREGAR. Las misiones en curso aparecen a la izquierda, bajo las barras
  (`hud.mission_label`).
- Lo que no quepa de la recompensa cae en una bolsa a tu lado.
- Fotos: `tools/zone_shots.tscn -- <dir> atalaya` (vista, puestos, arqueros, vecino, ventana de hablar y
  misión).
