# La Atalaya: vecinos, misiones, baúl y moneda

## Moneda de La Atalaya
- `vale_atalaya` («Moneda de La Atalaya», cobre con la torre en el centro) es la moneda del poblado. Se gana vendiendo en los puestos (`puesto_mercader`,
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
- Casa grande de la guardia (`casa_lider`, 12 × 8) de dos plantas.
  - Abajo, el salón de los tres defensores con arco o ballesta. Arriba, la jefa (`lider`, `"y": 2.8`): despacho y dormitorio.
  - `"upper"` en el layout: `h`, `stairs` [x0, z abajo, x1, z arriba], `walls`, `floor`, `furniture` y `props`.
  - Se sube por la escalera: `RouteBuilder.floor_at()` da la altura del jugador (world la pone en `player.floor_y`).
    La escalera tiene barandilla y colisiones; arriba hay paredes y barandilla del hueco a su altura.
  - Visibilidad: abajo se esconden `Planta2`, `Alto2` y el tejado, y también los muebles y vecinos de arriba
    (meta `up_nodes`). Arriba solo se quitan el tejado y lo alto de las paredes.
  - `find_target` no alcanza a lo que está en otro piso (más de 1,6 m de diferencia de altura).
  - Literas, mesas, cama, chimenea y armero de arcos son solo decoración (`"props"`).
- Torres: arqueros con `arco_recurvo` o `ballesta` alternos (`Npc.weapon`). La ballesta hace ×1,5 de daño
  y carga ×1,6 más lenta.

## Casas
- Son de madera (`RouteBuilder.house(..., wood = true)`): tablones con juntas, postes y tejado de listones.
- Sus muebles (Marker3D con meta "tipo") se convierten en contenedores con botín. La clave es
  `atalaya|p<n>` y lo que dejes dentro se recuerda un día.
- Tu baúl (`baul_atalaya`, `"keep": true`) está en `settlement.storage` y guarda tus cosas para siempre
  (clave `atalaya|baul`).

## Misiones (`data/missions.json`)
- Campos: `giver`, `town`, `type`, `title`, `text`, `where`, `reward` (objetos, monedas incluidas), `trust`,
  `min_trust` y `repeat` (segundos; 0 = una vez).
- Tipos:
  - `fetch` («ve a… y tráeme…»): `item` (objeto `type: quest`) y `place`. El sitio es un camino
    (`{"route", "poi", "offset"}`) o una zona (`{"map", "pos"}`).
  - `bring`: `items` que entregas de la mochila.
- Estados (`GS.mission_state`): `available`, `locked`, `active`, `ready`, `cooldown` y `done`.
- Con una misión `fetch` aceptada, al entrar en el sitio aparece un bulto con bengala
  (`world.spawn_mission_items`, grupo `mission_item`) que contiene el objeto. Si ya lo llevas, no sale.
- Ventana: `hud.open_dialog(npc)` lleva a la izquierda el retrato (cara y torso del vecino en 3D: `_portrait_vp`, mismo
  aspecto que en el mundo, `Npc.LOOKS`) con su nombre y la confianza. A la derecha, lo que dice en un bocadillo (cambia con el estado),
  lo que pide, dónde, la recompensa con iconos y AHORA NO / ACEPTAR / ENTREGAR. Las misiones en curso aparecen a la izquierda, bajo las barras
  (`hud.mission_label`).
- Lo que no quepa de la recompensa cae en una bolsa a tu lado.
- Mapa: en la ficha de cada zona, bajo «Estás aquí», sale el apartado «Misiones» (`hud.missions_for_zone`).
  - Lista las misiones que dan sus vecinos y las que tienes en curso con el objetivo allí o en uno de sus caminos.
  - Las que están en curso salen en tarjeta; las demás, en una línea con su estado.
  - Al tocar una se abre su ficha (`hud.open_mission_sheet`): historia, pasos tachados (`mission_steps`), recompensa y
    un recorte del mapa con el sitio (`"map_pos"` en missions.json). Sobre el papel, un sello rojo marca cada misión en curso.
- Capturas del mapa con misiones y propuesta de ventana con retrato y ventana con retrato: `tools/propuestas_mision.tscn -- <dir>`.
- Fotos: `tools/zone_shots.tscn -- <dir> atalaya` (vista, puestos, arqueros, vecino, ventana de hablar y
  misión).

## Cuadra y caballos (La Atalaya)

- `maps.json` → `atalaya.settlement.stable` = {"pos", "rot", "stalls"}: `Settlement.build_stable` levanta el cobertizo (establos
  abiertos por delante, pesebres, cubos, heno, tejado solo al fondo) y devuelve dónde va cada caballo; `world._fill_stable()`
  los pone (`Horse` en modo "stall").
- Coger uno pide confianza (`horse_trust`, 20). Desde entonces `GS.horse` = {name, coat, health, food, water, energy,
  slots (alforjas, `horse_slots`), where (zona o "stable"), mounted}. Solo uno a la vez; su establo queda vacío.
- `Horse` (scripts/world/horse.gd) en modo "follow" te sigue a unos pasos (si se atasca, aparece detrás de ti). Tocarlo (o
  su círculo en el HUD) abre `scripts/ui/horse_screen.gd`: caballo en 3D, barras, alforjas ↔ mochila, MONTAR/BAJAR, DAR DE
  COMER (`horse_food`), DAR DE BEBER (`horse_drink`, devuelve la botella) y MANDAR A LA CUADRA.
- Montado: `player` va a `horse_speed` (×1,7; a fondo galopa ×1,35 más) sin gastar tu aguante; gasta la energía del caballo
  (`horse_energy_drain`, doble al galope) que se recupera parado. Sin energía va casi a paso de persona. No se esquiva ni se
  agacha. El jinete usa `CharacterModel.animate_ride` y sube a `HorseModel.BACK_H`. Bajo tus barras sale `hud._horse_box`.
- Hambre y sed bajan con el tiempo (`horse_food_decay`, `horse_water_decay`); sin comer o beber pierde vida y, a 0, se vuelve
  solo a la cuadra. En la cuadra lo recupera todo (`horse_stable_regen`).
- Cambiar de zona montado o con el caballo a menos de 25 m: viene contigo (`world._horse_follows`).
- Modelo: `HorseModel` (4 capas, silla y alforjas, paso/galope). Fotos: `tools/horse_shots.tscn -- <dir> [icono]` (el icono del
  HUD `assets/icons/ui/caballo.png`) y `tools/caballo_shots.tscn -- <dir>`.

## Vecinos trabajando

- Cada trabajo tiene sus cosas delante (`Npc.WORK_PROPS` → `RouteBuilder.prop`): leñador con tocón, tronco y leña; herrero
  con yunque; el aguador, sus cubos. Los muebles decorativos (`RouteBuilder.PROP_SOLID`) y los vecinos quietos tienen colisión.
- Los vecinos que andan (ronda, aguador) giran el modelo respecto a su propio giro (antes andaban de espaldas).

## Base Centinela: el recinto de los supervivientes

- `maps.json` → `centinela.camp.survivors` = {"rect", "gate", "arsenal", "npcs"}: `Settlement.build_survivors` pone la valla
  interior, la puerta (`CampGate`, scripts/world/camp_gate.gd) y los militares vivos.
- La puerta no se abre mientras quede algún infectado activo en la base (`CampGate.remaining()`); al limpiarla
  (`world._check_camp_cleared`, cada segundo) se abre para siempre (`GS.cleared["centinela"]`).
- Más infectados (soldados, corredoras, blindados, purulentos) y el **Sargento infectado** (`creatures.json` "sargento",
  320 de vida, 55 % de blindaje de frente) guardando la puerta (grupo con `"at"`: sitio fijo).
- Dentro: arsenal (`arsenal_centinela`, se rellena cada día) y la Capitana Ortega con la misión «Munición para la base».
- Desarrollo: selector de confianza con La Atalaya (`settings_screen._trust_row`).
