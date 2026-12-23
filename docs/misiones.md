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
  - `clear`: abatir `kill` infectados en `place` (`{"map"}` o `{"route"}`); cada baja la cuenta `GS.mission_kill(map_id)`
    (también las de tus escoltas). Al llegar al número pasa a «Lista para entregar».
  - `rescue`: salvar a alguien (`"rescue"`: id, name, role, hp, say, `siege` [[tipo, n]]) en `place`. Lo monta
    `world._spawn_rescues` (ver Villamuralla).
- Más campos: `after` (misiones cumplidas antes), `hidden` (nadie la ofrece: sale de un encuentro), `guards` (escoltas).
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

## Puertas cerradas (La Atalaya y Villamuralla)

- La puerta del poblado es un `TownGate` (scripts/world/town_gate.gd): troncos en La Atalaya, chapa sobre acero en Villamuralla.
  `Settlement.build(root, cfg, markers, town, gate_open)` la monta abierta si `GS.trust_of(town) > 0`.
- La puerta empieza siempre cerrada. Con confianza, al acercarte sale el botón «Abrir puerta» / «Cerrar puerta» (icono
  `assets/icons/ui/puerta_abrir.svg` / `puerta_cerrar.svg`; `TownGate.interact`, `interact_reach` 3,6 m). Si te alejas
  más de `gate_autoclose_dist` (14 m) con ella abierta, se cierra sola (salvo durante un asedio).
- Con confianza 0, `world._town_guard` cada fotograma: a menos de `town_warn_dist` (20 m) de la puerta te avisan («¡ALTO!…»);
  a menos de `town_shoot_dist` (11 m) te disparan cada `town_shot_every` s desde la torre más cercana (`Npc.shoot_player`,
  daño `settlement.guard_damage`: 22 por defecto, 30 en Villamuralla). Si sigues, te matan.
- Con confianza ya no disparan: abres tú con el botón.

## Encuentros (`data/events.json`)

- Al entrar en una zona, `world._spawn_events` mira cada encuentro (`GS.event_check`): `zones`, `needs` (`trust_max`,
  `map_pieces`) y las entradas que faltan (`wait`). Solo sale uno a la vez, a `dist` metros de donde apareces.
- `allies`: supervivientes (`Ally`, scripts/world/ally.gd) con su `mode`: `flee` (huye pidiendo ayuda) o `fight` (se defiende).
  En el encuentro aguantan más (`event_ally_armor`) y pegan menos (`event_ally_damage`): sin ti no lo cuentan.
- `zombies`: [tipo, cuántos]; van a por ellos (`creature.prey`; los infectados también eligen aliados cercanos y les
  pegan con `take_hit`). No reaparecen (meta `event`).
- Sin infectados y con alguno vivo → a salvo (`mode safe`, «Hablar»): `trust` con el pueblo, `xp`; al hablar,
  `hud.open_speech(...)` con su retrato y `talk`.
- Si mueren o te vas sin salvarles, `GS.event_fail`: vuelven a salir a la `retry_visits`-ésima entrada (3) en una de sus zonas.
- **rescate_atalaya** (La Arboleda, El Pedregal, Pinar del Cuervo, con confianza 0 en La Atalaya): Nico, explorador, huye de
  3 infectados y una corredora. Salvarle da +10 y abre las puertas de La Atalaya.
- **patrulla_villamuralla** (Pinar del Cuervo y Cantera, con el trozo III y confianza 0 en Villamuralla): Leo y Vera,
  de la patrulla, rodeados por soldados, infectados, un blindado y una corredora. Al hablar te ofrecen `rescate_dani`
  (`mission`) y pasan a ser tus escoltas.

## Escoltas (`"guards"` en una misión)

- Al aceptar (`GS.start_mission`) se copian a `GS.missions[id].guards` con `dead: false`. `world._spawn_escorts` los pone a tu
  lado en cada zona o camino (`Ally` en modo `follow`, por filas; si se quedan a más de 40 m aparecen detrás de ti) y pelean
  con su arma (lanza, arco, ballesta, fusil).
- Si cae uno (`Ally.died` → `GS.guard_died`) te avisan; al entregar ganas `trust × (1 − lose_per_guard × caídos)`
  (`GS.mission_trust`, mínimo el 20 %). La tarjeta y la ficha del mapa dicen quién va y quién ha caído.
- Al entregar se despiden y se van.

## Misiones nuevas de La Atalaya

| Id | Quién | Tipo | Qué | Escoltas | Pide | Premio |
|---|---|---|---|---|---|---|
| patrulla_pinar | Cabo Ruiz | clear | 8 infectados en el Pinar del Cuervo | Hugo (lanza), Sara (arco) | conf. 10 | 15 monedas, 10 flechas, +8 |
| provisiones_carretera | Marta | fetch | caja de provisiones en el almacén de la tienda de la Carretera Vieja | Íker (ballesta) | conf. 5 | 14 monedas, 2 conservas, +7 |
| hierro_empalizada | Bruno | bring | 8 lingotes de hierro y 30 clavos | — | conf. 15 | 22 monedas, +8 |
| nido_cantera | Tomás | clear | 12 infectados en la Cantera del Tajo | Hugo, Sara, Íker | conf. 20, tras patrulla_pinar | 30 monedas, 4 lingotes, +12 |
| senales_oeste | Elena (jefa) | fetch | diario del explorador en el barracón oeste de la Base Centinela | Hugo, Sara, Íker | conf. 35, tras empalizada_lider y nido_cantera | 40 monedas, 20 flechas, +15 (abre el asedio) |

El trozo III ya no se compra en el mercader: está en el coche de mando del asedio (ver más abajo).

## Villamuralla (parte III)

- Zona `villamuralla` (`maps.json`, trozo 3, nivel 14): `settlement.style = "hormigon"`: muro de hormigón con placas de chapa
  y contrafuertes (`Settlement._concrete_wall`), torres metálicas con tiradores de fusil (`_rifle_tower`, `fusil_asalto` /
  `rifle_cerrojo`), casas de ladrillo y tejas (colores en `houses[i][4..5]`).
- Edificios: ayuntamiento de dos plantas (`casa_lider`, arriba la alcaldesa), **cárcel** (`carcel`: tres celdas con barrotes,
  literas, un preso y la mesa del carcelero), **farmacia** (`farmacia`: mostrador, estanterías registrables, cruz verde) y
  **armería** (`armeria`: armeros de fusiles, cajas, el armero en su yunque). Muebles decorativos nuevos: `barrotes`,
  `mostrador`, `cruz_farmacia`, `armero_fusiles`.
- Moneda: `ficha_villamuralla` (ficha de latón con la muralla). Puestos: `armero_villamuralla` (armas de fuego y munición; las
  mejores con confianza) y `botica_villamuralla` (medicinas, comida y agua). Venden con `vm_vender_*` / `vm_comprar_*`.
- Vecinos (`Npc.LOOKS` con `"tint"`: uniforme azul pizarra de la patrulla): Irene Valdés (alcaldesa), Capitán Andrés Moreno,
  Lucía (boticaria), Marcos (armero), Ramón (carcelero), el preso, Leo, Vera, Dani, albañil, hortelana, aguadora y cocinero.
- Cómo se entra: con el trozo III, en el Pinar o la Cantera sale la patrulla rodeada (`patrulla_villamuralla`). Salvarles y
  hablar con ellos → `rescate_dani` (oculta, `type rescue`): Dani está en el refugio de montaña del Paso de la Sierra con
  4 infectados y un acorazado que solo atacan cuando llegas tú (a menos de 34 m). Sin infectados, hablas con Dani:
  misión cumplida (+15 confianza, 20 fichas) y te llevan al pueblo sin gastar energía (`world.finish_rescue`).

| Id | Quién | Tipo | Qué | Escoltas | Pide | Premio |
|---|---|---|---|---|---|---|
| muralla_hormigon | Irene | bring | 20 cemento y 12 varillas | — | conf. 5 | 30 fichas, 3 componentes, +10 |
| farmacia_playa | Lucía | fetch | caja de medicamentos en la casa de la playa (camino del Puerto) | Vera | conf. 10 | 22 fichas, 3 vendas avanzadas, +9 |
| patrulla_paso | Capitán Moreno | clear | 10 infectados en el Paso de la Sierra | Leo, Vera | conf. 15 | 25 fichas, 20 balas de fusil, +10 |
| municion_muralla | Marcos | bring | 30 balas de fusil y 20 cartuchos | — | conf. 10 | 30 fichas, 3 componentes, +8 |
| piezas_armeria | Marcos | bring | 6 componentes y 4 de acero | — | conf. 20, tras municion_muralla | 25 fichas, rifle de cerrojo, 10 balas, +10 |
| comida_carcel | Ramón | bring (cada 2 h) | 6 latas de carne | — | conf. 5 | 15 fichas, +5 |

- Fotos: `tools/encuentro_shots.tscn -- <dir>` (Nico, puertas cerradas, patrulla, Dani y sus ventanas) y
  `tools/zone_shots.tscn -- <dir> villamuralla 0,10 -21,-27 21,-27.5 -27,-9`.
- Tests: `test_encuentros` (se puede lanzar solo con `SOLO=test_encuentros godot --headless res://tests/test_runner.tscn`).
  En los tests los encuentros solo salen con `GS.test_events = true`.

## Los Chatarreros (enemigos humanos)

- Criaturas con `"human": {role, weapon, scale}` (modelo `Npc.make_model`, arma en la mano) y, si disparan,
  `"shoot": {range, damage, interval, acc, sound}`: `creature._ranged_ai` se para y dispara (`fire_at`: acierta según
  distancia, agachado te dan menos; se ve el trazo) si te ve sin paredes por medio (`has_line_to`: rayo contra cuerpos
  estáticos: árboles, rocas, empalizadas, casas). `"static": true` = vigía que no se mueve de su torre.
- Tipos: `chatarrero` (machete), `chatarrero_tirador` (pistola), `chatarrero_escopeta` (de cerca, chaleco de chapa),
  `chatarrero_vigia` (rifle, en las torres del Desguace), `jefe_chatarrero` («El Desguazador», 650 de vida, escopeta,
  45 % de blindaje de frente). Ropa en `Npc.LOOKS` (`chatarrero`, `chatarrera`, `jefe_chatarrero`: cuero negro y rojo).
- **Coche blindado** (`coche_blindado`, `scripts/world/armored_car.gd` + `VehicleModels.armored_car`): todoterreno con
  chapas soldadas, pinchos y un tirador con fusil en la torreta. Conduce hasta `goal`, baja su tripulación
  (`world._car_arrived`) y dispara: a ti si estás a menos de 14 m; si no, a los vigías de las torres (los Npc arqueros tienen
  `hp`, `take_hit` y caen); si no quedan, a ti o a tus escoltas. Las flechas no le hacen nada (los arqueros no le apuntan),
  de frente para la mitad, a golpes ×0,6; el molotov sí le quema. Destruido deja sus restos (`restos_blindado`, se
  registran). El de mando (banderín rojo, `carries_map`) lleva el trozo III.

## El asedio (misión `defend`)

- `"siege"`: `delay` (cuenta atrás), `warn`, `start`, `win`, `xp` y `waves` [{t, spawn [[tipo, n]], from [[x, z]…],
  cars [{from, to, map, crew}], msg}]. `world._check_siege` lo arranca al estar en `place.map` con la misión en curso;
  `_update_siege` (cada segundo) suelta las oleadas y lo da por ganado sin atacantes en pie (`won`). Si te vas, vuelve a
  empezar al volver. Cada vigía caído (`lost`) quita un 8 % de la confianza (`lose_per_defender`).
- Los restos del coche de mando se recuerdan (`missions[id].wreck`): si te vas sin registrarlo, siguen ahí con el mapa.
- **asedio_chatarreros** (Elena, tras `senales_oeste`, conf. 35): dos coches blindados (uno con el mapa) con su tripulación
  y, a los 35 s, más Chatarreros a pie por los lados. 60 monedas, 4 componentes, +18.
- **horda_empalizada** (Cabo Ruiz, tras `patrulla_pinar`, conf. 25): tres oleadas de infectados (corredoras, acorazado,
  gritona, blindados, purulento) contra la empalizada.

## Más misiones (escolta, rescate, caza, exploración)

| Id | Quién | Tipo | Qué |
|---|---|---|---|
| caravana_marismas | Pablo | escort | llevar a Pablo vivo a las Marismas (se entrega sola al llegar) |
| caceria_jabalies | Lucas | clear (`kill_kind: jabali`) | 3 jabalíes con Hugo, en cualquier zona |
| vecino_desaparecido | Rosa | rescue + `bring_home` + `trail` | seguir el rastro de sangre por el Pinar, salvar a Martín de 3 lobos y traerlo |
| escolta_ines | Inés | escort | llevar a la doctora a la Base Centinela |
| ojos_desguace | Elena | explore (trozo III) | control de la Carretera del Desguace: emboscada de 5 Chatarreros, con Sara |
| puesto_cantera | Tomás | explore (trozo III) | puesto de los Chatarreros en la Cantera: emboscada con un coche blindado, con Hugo e Íker |
| infiltracion_desguace | Elena | fetch | los planos del Desguazador en el despacho de su nave |
| preso_fugado | Ramón (Villamuralla) | rescue + `bring_home` + `reward_free` | el preso, perseguido por Chatarreros: devolverle (fichas, +10) o dejarle ir (balas y componentes, +2) |
| gasolinera_tomada | Capitán Moreno | explore | echar a los Chatarreros de la gasolinera de la Carretera Vieja, con Leo |
| golpe_desguace | Irene (alcaldesa) | clear (`kill_kind: jefe_chatarrero`) | acabar con el Desguazador con Leo y Vera (100 fichas y un fusil de asalto) |

- `escort`: el escolta con `"vip": true` va contigo sin arma; si muere, `GS.fail_mission` (se puede volver a pedir).
  `world._check_arrivals` la cumple al entrar en `place.map` con él vivo (`"auto": true` → se entrega sola).
- `explore`: una columna de humo marca el sitio (`world._spawn_ambushes`); a menos de `radius` (11 m), emboscada
  (`ambush`, puede llevar `coche_blindado` con `crew`); sin enemigos en pie, `explored`.
- `rescue` con `bring_home`: tras salvarle, «Hablar» → te sigue como escolta vip hasta `home`. Con `reward_free` hay dos
  botones (dejarle ir = `choice: free`, recompensa `reward_free` y confianza `trust_free`). `trail`: gotas de sangre desde
  donde apareces (`world._make_trail`).
- `piece`: la misión pide ese trozo de mapa (si no, «locked» con su propio aviso). Vecinos con `"away"`: no están en el
  pueblo mientras van contigo (o si el preso se escapó para siempre).

## El Desguace (parte III)

- Zona `desguace` (`maps.json`, trozo 3, nivel 18, 150 × 150): `"raider_town"` → `RaiderTown.build`
  (`scripts/world/raider_town.gd`): muralla de coches aplastados y chapas con pinchos, puerta entre dos autobuses quemados
  con cartel, 8 torres de andamio con vigía (`creatures` con `"on_towers"`), montañas de chatarra, grúa con coche colgando,
  bidones con fuego, jaulas con presos y garaje con dos coches blindados. Casuchas y la nave del jefe (`nave_jefe`: trono de
  neumáticos y despacho) en `"houses"`, con muebles registrables.
- Chatarreros dentro de la muralla (grupos con `"area"`), reaparecen despacio (`respawn` en segundos reales).
- Camino `r_centinela_desguace` («Carretera del Desguace»): control de coches y coches abandonados.
- Fotos: `tools/asedio_shots.tscn -- <dir>`. Test: `test_chatarreros`.


## Perro de compañía

- **Encuentro:** sin perro, al ir andando por un camino (nivel 3 o más) hay un 35 % de que aparezca uno **herido** junto al
  sendero (`world._maybe_hurt_dog`, `dog_route_chance`); se oyen sus gemidos y sale un aviso. «Ayudar al perro» pide **una venda y
  algo de carne** (cruda, asada, seca o en conserva): se cura, recibe un nombre y se viene contigo (`GS.adopt_dog`, `GS.dog`).
- **Te sigue a todas partes** (también al búnker); si se queda atrás o atascado, aparece detrás de ti.
- **Ladra y marca:** cuando un enemigo se acerca a 16 m le ladra (sonido `ladrido`), sale «¡Nala ladra! Algo se acerca» y le
  pone un «!» rojo encima un par de segundos.
- **Muerde** (12 cada 1,1 s) al enemigo que te ha visto y está a menos de 9 m de ti. Los infectados también le atacan (grupo
  "ally"); a 0 de salud queda **tumbado**: una venda lo levanta (50 de salud). Si cambias de zona, se recupera a 25 y te alcanza.
- **Su ventana** (tocarlo): salud, «Dar de comer» (+40), «Quédate en el refugio» / «Ven conmigo» y «Rastrear».
- **Rastrear:** una vez al día por zona (no en el refugio, poblados ni búnker) corre a un sitio cercano, escarba y deja un
  **alijo enterrado** (`alijo_enterrado`: comida, agua, vendas, munición, pólvora, piezas…). `world.dog_track/dog_found`.
- **Guardar el refugio:** se queda dando vueltas junto a la casa y pelea con lo que entre (también en los asaltos).
- Código: `scripts/world/dog.gd` (`Dog`), `scripts/world/dog_model.gd` (`DogModel`), `hud.open_dog`. Test `SOLO=test_perro`;
  fotos `tools/perro_shots.tscn -- <dir>`.


## Caravana de Ruperto (comerciante ambulante)

- **Cuándo y dónde:** algunos días reales (60 %, `caravan_chance`) la caravana acampa todo el día en uno de los caminos que unen
  dos zonas a las que ya puedes ir (`GS.caravan_today()`, igual para todo el día). Al llegar a cualquier zona, una vez al día,
  sale el rumor: «Dicen que hoy la caravana de Ruperto está en: …». En ese camino, a mitad del recorrido, junto al sendero:
  carromato de lona a rayas con mostrador, la mula, una hoguera y Ruperto (`world._spawn_caravan`).
- **Su puesto** (estación `caravana`, comerciante sin poblado, no da ni pide confianza):
  - **Con monedas** / **Con fichas:** 5 cosas raras al día de una lista de 12 (`"offer"` en `recipes.json`, `"rotate": 5`,
    `GS.caravan_offers()`): rifle de cerrojo, arco compuesto, mochila táctica, chaleco, estimulantes, circuitos avanzados,
    baterías, tarjeta verde del búnker, balas de rifle, traje de buzo, botiquines y pólvora. Cada una se paga con monedas de
    La Atalaya o con fichas de Villamuralla.
  - **Cambio:** 4 monedas → 3 fichas y 4 fichas → 3 monedas.
  - **Vender:** 5 pieles → 2 monedas; 15 de chatarra → 2 fichas.
- Ajustes → DESARROLLO → **En el próximo camino: PERRO / CARAVANA** (`GS.dev_dog_next`, `GS.dev_caravan_next`) los hacen salir
  en el siguiente camino que recorras andando.
- Test `SOLO=test_caravana`; fotos `tools/caravana_shots.tscn -- <dir>`.

## Historia por actos

**Acto I (trozo I), en solitario** — misiones con `"solo": true` (sin nadie que las dé): `GS.solo_tick()` las acepta y las
cumple solas (cada segundo desde world). Tipos nuevos: `visit` (llegar a `place.map`) y `pieces` (tener `pieces` trozos).
1. `solo_arboleda` — Explorar la arboleda.
2. `solo_trozo` — Registrar al superviviente caído de la arboleda (trozo II).
3. `solo_atalaya` — Llegar a La Atalaya.

**Acto II (trozo II), La Atalaya**: encargos de los vecinos → `expedicion_emboscada` (con Sara a la casa de labranza del camino
del pinar: emboscada) → `senales_oeste` (pide la expedición) → `asedio_chatarreros` (da el trozo III y 1 crédito).

**Entre el asedio y el asalto, Villamuralla y la cooperación** (piden `provisiones_villamuralla`):
- `provisiones_villamuralla` (Marta): acompañar a Bruno por el Paso de la Sierra; coches averiados cortan la carretera
  (`control_coches` del tramo `r_cantera_villamuralla`), salen los Chatarreros y **hieren a Bruno** (`"hurt_guard"`, `"hurt_left"`,
  `"hurt_msg"`: le deja con el 30 % de vida). 1 crédito y confianza con los dos pueblos (`"trust_other"`).
- Investigación: `inv_rastro_chatarreros` (Leo, emboscada en la carretera del Desguace) → `inv_ordenes` (traer las órdenes
  del Desguazador) y `coop_patrulla` (Sara y Leo: 6 Chatarreros; 1 crédito).
- Cooperación y comercio: `coop_sal` (sal y carne para La Atalaya, 1 crédito) y `coop_medicinas` (Inés manda medicinas a
  Villamuralla, 1 crédito).

**Asalto al Desguace** (`golpe_desguace`, la alcaldesa): `"needs_trust"` 40 con La Atalaya y con Villamuralla y `"after_n"` 4 de
{rastro, órdenes, sal, medicinas, patrulla, gasolinera, planos del Desguace}. Seis escoltas: Leo, Vera y Ramón (Villamuralla) y
Sara, Tomás y Ruiz (La Atalaya). Recompensa: fichas, monedas, fusil y 2 créditos.

**Créditos** (`GS.credits`, recompensa `"creditos"`): moneda exclusiva que no va a la mochila. Se ganan en asaltos (asedio,
asalto al Desguace, asaltos al refugio rechazados) y en las misiones de cooperación. Reiniciar habilidades cuesta 1.

## Misiones de diciembre 2026

- **La cura de Lucía** (Villamuralla, la boticaria, tras «Medicinas de la playa»): tarros y alcohol → muestras de la farmacia de
  Valdecruces → 8 bajas en la Central → piezas para la centrifugadora → un acorazado. Premio: 3 vacunas experimentales.
- **El faro del puerto** y **El barco del muelle** (en solitario, al pisar el puerto): Marina arregla el faro en 3 fases; con el faro
  encendido vuelve el mercader del muelle (2 piezas de barco al día) y Andrés arregla su barco en 3 fases y te lleva a las Marismas.
- **Perdidos en la mina** (Tomás): rescatar a Paco en la segunda galería en 15 minutos (`time_limit`).
- **La radio de la base** (la capitana de la Base Centinela, tras «Munición para la base»): tres alijos (Pedregal, Marismas, Valdecruces).
- **Buen olfato** y **Un chaleco para el perro** (Lucas): el perro rastrea dos veces al día y le hacen menos daño.
- **La traición** (Elena, tras la infiltración en el Desguace): la carta del chivato y elegir quién es (el aguador; fallar quita confianza).
