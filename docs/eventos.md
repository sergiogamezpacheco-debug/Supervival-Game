# Eventos del calendario

Todo sale de `data/calendar.json` y `data/market.json`; las fechas usan la hora local del móvil
(`Calendar`, `scripts/world/calendar.gd`). En tests se fija la fecha con `GS.forced_date = {year, month, day, hour, minute, second}`.

## Evento de la semana (lunes a domingo, por turnos)
| id | Qué pasa |
|---|---|
| `horda` | Los infectados dan ×1,5 de experiencia y pueden soltar objetos (`drops`); Valdecruces se llena en la mitad de tiempo. Sin créditos. |
| `convoy` | Cada día un camión militar volcado (`convoy_militar`) en una zona de la lista, con chatarreros e infectados; aviso una vez al día. |
| `fiebre` | Desprendimiento en la Cantera (`spot`) con vetas extra de mineral. |

## Fin de semana cooperativo
Desde el viernes a las `from_hour`: con un amigo en la partida ×`xp_mult` de experiencia y regalos ×`gift_mult`.

## Mega horda (`MegaHorde`, `scripts/world/mega_horde.gd`)
- Pueblo: `towns[semana % 2]`. Jueves y viernes antes de las `hour` = preparación; viernes `hour`..+`live_hours` = asedio.
- Aviso al entrar el jueves. Durante la preparación el pueblo deja construir solo defensas (`base.town`, casillas libres en
  `data/build_masks.json`, generado con `tools/scatter_mask.tscn -- --build`), hasta `defense_half` metros del centro.
- Adarve con escaleras (`Settlement.walk_spec/walk_height`). Puesto de provisiones (`provisiones`, `"siege_post"`) en la plaza:
  lo que se deja ahí lo usan los 12 defensores (armas a distancia con su munición, cuerpo a cuerpo, medicinas, comida).
- En el pueblo a la hora: oleadas reales (`world.start_mega/_update_mega`). Si no estás, se resuelve solo (`MegaHorde.resolve`).
- Informe en papel (`scripts/ui/siege_report.gd`): bajas por defensor y tuyas, muertos del pueblo, resultado y recompensas
  (`MegaHorde.rewards/claim`: experiencia, monedas, confianza, objetos; con victoria uno de `victory_items`).

## Gran mercado (`Market`, `scripts/world/market.gd`)
- Primer sábado del mes (y su domingo) desde las `from_hour`; pueblo según el mes. Verbena, puesto exclusivo
  `mercado_<pueblo>` (recetas `verbena_*`, solo con la moneda del pueblo, `"limit"` por mercado) y tablón LO MÁS BUSCADO
  (`Market.demand()`, fijo por mercado).
- Tu puesto (`puesto_jugador`, `"market_stall"`): tasa `fee` en monedas de La Atalaya; vende solo cada `sell_every` s
  (también con el juego cerrado), lo buscado ×`demand_mult` de precio y más a menudo. COBRAR paga en la moneda del pueblo;
  al acabar vuelve lo no vendido y se cobra lo pendiente (`Market.settle`). Estado en `GS.market`.

Tests: `SOLO=test_eventos`, `SOLO=test_mercado`.

## Motín en el Penal (`PrisonEvent`, `scripts/world/prison_event.gd`; datos `data/prison.json`)
- Mega evento solo para la sala (2 a 4 jugadores; DESARROLLO «Probar el Penal» = solo). El anfitrión lo empieza desde JUGAR CON
  AMIGO > MOTÍN EN EL PENAL (votación del viaje, sin energía), una vez al día (`GS.prison`); un invitado que ya lo hizo ayuda sin premio.
- Zona `penal` (`"no_travel"`, no sale en el mapa): `Prison.build` (muro con concertina, torres, cancela arrancada, alcantarilla,
  focos) + casas `armeria_penal`, `modulo_celdas` x2, `despacho_alcaide`, `almacen_penal`; banco de armas nivel 3 (sin planos en el
  penal) y `reserva_penal` (cajón común: el del anfitrión, los invitados cogen/dejan por req). Cada motín empieza de cero
  para todos (`world._reset_penal`: `maps_state.penal` y `route_loot` `penal|…` se borran al ir, también por `go_floor` al ir junto
  al anfitrión; las trampas del penal no se guardan ni se cargan). Un invitado que llega antes que el anfitrión pasa a seguirle
  cuando este aparece (`_become_follower`: fuera sus infectados y trampas sueltas).
- Nivel (`"levels"` en prison.json: Fácil, Normal, Difícil, Pesadilla con `count`, `hp`, `dmg`, `reward`): lo elige el anfitrión en
  la preparación con el botón NIVEL bajo ¡LISTOS! (`set_level`, da la vuelta); va a la sala en `pe.lv`. Debajo, OLEADA (`set_start_wave`,
  `start_wave`, `pe.sw`): se empieza en esa oleada al acabar la preparación (las de antes no dan premio; el cofre va por la alcanzada).
- Caminos de los infectados: dentro del pabellón `NavRooms.next_point` (Dijkstra por los huecos, las ventanas cuentan 6 m más, desde fuera
  la distancia rodeando el edificio con `outside_dist`; ya en el hueco, el punto pasa 1,3 m al otro lado según la pared). Por fuera
  `world.outdoor_goal` (grafo de visibilidad con las esquinas de cada casa a 1,2 m, `_obst_graph`; a las casas sin habitaciones, por su
  puerta). `creature._nav_detour` se queda con el punto 1,6 s (`_nav_commit`) para no ir y venir. En las oleadas siempre saben dónde
  estáis (`_called` cada medio segundo). Medir atascos: `godot --headless --fixed-fps 60 res://tools/atascos.tscn -- [s]`
  (`SITIO=<sitio>`, `SEGUIR=1` sigue a uno).
- Preparación (`prep`, 180 s máx., ¡LISTOS!): estanterías con armas prestadas (`"loan"` en el contenedor → `stack.loan`;
  `PrisonEvent.strip_loans()` al salir), armero blindado con `"needs": "tarjeta_alcaide"` (en el escritorio del despacho), material
  de obra. Construir en el patio (`base.town = "penal"`, solo `build` de prison.json, sin nivel; casillas tapadas por edificios en
  `_block_cells`) en la preparación y en los descansos. Defensas nuevas: `sacos_terreros` (spikes sin daño) y `alambre_espino`
  (frena: `creature.slow_t`).
- 12 oleadas (`waves`; para 2 jugadores, `players_mult` según los que hay; `cap` vivos a la vez, el resto va entrando cada
  `trickle` s; `sewer` también por la alcantarilla). Jefes al azar (`bosses`, sin repetir) en 4, 7, 10 y 12 (+ `final` recluso_1),
  vida ×(1 + 0,5 por jugador extra) y un rasgo (`affixes`: rabioso, acorazado = `shot_mult`, invocador, incendiario,
  regenerador). Jefes nuevos: alcaide (escopeta, `summon`), antidisturbios (`front_armor` 0,9), reclusa (trepa y salta),
  perro_presa (`mesh` perro_salvaje, `pack`; se enfurece sin jauría), recluso_1 (`phase2`).
- Pabellón central (`pabellon_penal`, 22 x 12, dos plantas): `"side_doors"` (puertas laterales), `"upper"` con `"windows"`
  (troneras con antepecho: `RouteBuilder._window_wall`), `"rooms"`/`"links"` = mapa de habitaciones (`NavRooms`,
  `world.nav_goal`: las criaturas van por puertas y escalera con `creature._nav_detour`; `creature._floor_y` = `world.floor_y_for`
  para subir escaleras; el forjado es un choque solo para balas y vista, capa `RouteBuilder.SHOT_LAYER`; las trampas se ponen arriba
  y solo las pisan los de esa planta), `"low_windows"` (ventanas bajas rotas: la `Barricade` "ventana" sin tapiar choca hasta 1 m = antepecho; se saltan: `_update_windows` → `player.vault` (clip `ClimbUp_1m`, empujando contra ella) y `creature.vault` si a quien persigue está al otro lado), `"barricades"`
  [x, z, giro, ancho, planta, tipo] → `PrisonEvent.Barricade` (grupo "structure": los rompedores la golpean). Escalera ancha
  (1,6 m) que sube del fondo (z 5,5) al pasillo (z 2) y sale por un hueco de la pared de arriba (`"stairs_open"` = tramo abierto
  para entrar de lado; la escalera vale en los dos sentidos). Los demás edificios tapian su puerta (se crea sola).
- Verja perimetral (`_build_fence`, `fence`): paneles de ~4 m (`Barricade` con `style` "verja"; `intact` = entera, `gate` = la
  cancela, electrificada). `holes` boquetes abiertos de salida (semilla del mapa: iguales en la sala). Los infectados salen
  fuera (`from`, por los cuatro lados) y `world.nav_goal` → `fence_goal` los manda al boquete más a mano; si no hay, van
  derechos y tiran la verja (`creature._break_wall` usa la anchura del panel). Vida en `hp` (prison.json).
- Tapiar (`barricade_action` → `_work`/`_update_work`): puerta 5 s, ventana 3 s, boquete 5 s, reforzar 1,5 s (`work`), con
  martillazos (`player.gesture` de `HAMMER_CLIPS` cada `HAMMER_EVERY` s; moverse lo corta) y tablones que van apareciendo; coste en `work_cost` (madera, se paga al terminar). Las puertas y
  ventanas llenas se pueden destapiar («Quitar tablones»). El invitado guarda lo que tapió en `_pending` (no deja que el estado viejo del anfitrión lo deshaga y reenvía el req cada 2,5 s, hasta 4 veces). En el penal los muertos no sueltan bolsas (`world._on_creature_killed`) y al entrar se quitan las viejas (`_clear_bags`). Trampas y minas en grupo: las pone el anfitrión (req `trap` con la altura `y`), las manda en `pe.tr` (altura en el índice 7) y sus explosiones en `pe.bx` (altura al final); el invitado ve copias (`replica`) y detona las suyas con req `det`. Estado al invitado en `pe.bc` (vida × 2 + 1 si está entera); obras
  por req `barr`.
- Taller del patio (`taller_motin`, `"all": true` en stations.json): `DB.recipes_for` le da las recetas de todos los bancos (salvo
  comerciantes, granja y `"skip"`) y `station.is_workshop()` las hace al momento. Sirena antiaérea (`sirena`) al empezar cada oleada.
- Tareas: `generator` (se va la luz: `Gen` se repara con 3 chatarra; con luz, la valla eléctrica de la cancela quema), `rescue`
  (preso en el Módulo B: `Ally` que se une al llegar). Descanso `break` con caja de suministros (`no_drop` en la 11).
- Caído (`GS.downable/downed`, señal `went_down`): te quedas tumbado y quieto `down_time` s (sin gatear: no hay ese gesto); un compañero te levanta tocándote 3 s
  (`Companion.downed` ← `"dn"`, req `revive`); si no, fuera hasta el siguiente descanso. Todos en el suelo = se acaba.
- Final: fichas por oleada y por jefe (`ficha_penal`), cofre según la oleada (`rewards.chest`), estación `economato` (ropa
  antidisturbios y de preso con `"tint"`, accesorios, planos, munición), informe y logros `motin`/`carcelero` (marco `barrotes`).
- Cooperativo: el anfitrión manda `pe` (`net()`: fase, oleada, tiempo, generador, jefes, caja, barricadas `bc`, preso `ps`,
  fuegos del jefe incendiario `fx`, resultado), `rs` (reserva) y `pv`
  (defensas subidas a `basesnap/<sala>/penal`); los invitados `net_apply`, `reserve_apply`, `world.load_shared_base`, y sus obras
  van por req `bop` con `"z": "penal"`. Test `SOLO=test_penal`.
