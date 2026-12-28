# Supervival — notas para Claude

- Motor: Godot 4.4.1, GDScript, renderer GL Compatibility. Todo se construye por código
  (no editar escenas a mano salvo `scenes/main.tscn`, que solo carga `world.gd`).
- El usuario trabaja **solo desde Android**: no tiene editor. Cada cambio debe poder probarse
  con el APK que genera `.github/workflows/android.yml` y se publica en Releases.
- Contenido en `data/*.json`. Antes de añadir código para un objeto/receta, mira si basta con datos.
- Idioma del juego y del código comentado: español. Nombres, arte y textos propios: no copiar
  nombres, iconos ni UI de Last Day on Earth (solo mecánicas).
- Antes de hacer push, ejecutar en local:
  ```
  godot --headless --import
  godot --headless res://tests/test_runner.tscn   # debe salir con código 0
  ```
  y añadir tests en `tests/test_runner.gd` para cada mecánica nueva.
- Los toques en tests se envían en coordenadas de ventana:
  `get_tree().root.get_final_transform() * posicion_en_canvas`.
- Capturas para revisar la interfaz (la máquina tiene Xvfb + llvmpipe, ~5 fps):
  `xvfb-run -s "-screen 0 1280x720x24" godot --audio-driver Dummy --rendering-driver opengl3 res://tools/screens.tscn -- /tmp/screens`
- Ropa: objetos `type: wear` en `data/items.json` (`slot`, `model` = clave de `CharacterModel.CLOTH`).
  `GS.testing = true` en tests y herramientas para no abrir la pantalla de creación de personaje.
- Hora y lluvia salen del reloj real (`GS.hour()`, `GS.raining()`); tests y capturas fijan
  `GS.forced_hour = 12.0` y `GS.forced_rain = 0` para no depender de la hora a la que se ejecutan.
- Iconos: `assets/icons/items/<id>.png` recortados de los diseños del usuario (`docs/diseno_*.jpg`) con
  `tools/iconos/recortar.py`; si no hay PNG, `<id>.svg` de `tools/iconos/generar.py`. `DB.item_icon(id)` prefiere PNG.
  El usuario quiere los iconos IGUALES a sus diseños: recortarlos, no redibujarlos. Los objetos sin lámina se
  modelan en 3D con el mismo estilo (`tools/item_render.tscn` + `recortar.py --contorno`), nunca dibujos planos.
- En tests, tras un fotograma lento (modelos 3D, miniaturas) esperar `process_frame` y no solo
  `physics_frame` antes de comprobar un toque: si no, el evento aún no se ha procesado.
- Herramientas (`type: tool`) no se equipan: se usan desde el inventario (`GS.best_tool`); en la
  mano solo van armas. Iconos de interfaz en `assets/icons/ui/` (`DB.ui_icon`).
- Sonido: autoload `SFX` (`SFX.play("golpe")`, ajustes en `SFX.settings`); WAV en `assets/audio/`.
  En tests, `world._process` copia el joystick a `player.move_input`: usar `process_frame` o fijarlo a mano.
- Mapas en `data/maps.json`; criaturas genéricas en `scripts/world/creature.gd` (aggressive/neutral/passive).
- Construcción: `scripts/world/base.gd` (cuadrícula 2 m; claves "i,j" casillas, "i,j,d" bordes). Modos de `world.build_mode`:
  place, upgrade, upgrade_all (toda la casa), demolish, move/moving (mover muebles); tiers madera/piedra/hormigón armado
  (`docs/estructuras.md`). Suelo bajo muebles permitido; paredes solo si no atraviesan un mueble (`base._crosses_edge`).
- Niveles: `data/levels.json` + `"unlock"` en recetas, estaciones, estructuras y mapas (`docs/niveles.md`).
  `GS.add_xp(n)`; con `GS.testing` se empieza en el nivel 100 (los tests de bloqueos fijan `GS.level`).
- Peso: `"weight"` en cada objeto (un test lo exige); `GS.carry_weight()`, `GS.carry_capacity()`, `GS.load_ratio()`.
- Minimapa: `scripts/ui/minimap.gd` (cámara cenital propia; criaturas y jugador en la capa 2 para que
  salgan como iconos de `assets/icons/minimap/`, recortados con `tools/iconos/minimapa.py`).
- Ajustes: `scripts/ui/settings_screen.gd` (diseño `docs/diseno_ajustes.jpg`); valores en `SFX.settings`
  (`SFX.DEFAULTS`), gráficos con `apply_graphics(world)`. Los cambios se aplican al momento pero solo se guardan con
  GUARDAR (`save()`). Zoom de cámara: `world.zoom()`/`set_zoom()` (ajuste `zoom`, pellizco con dos dedos).
  Redes, soporte y textos legales en `data/info.json`. Pestaña DESARROLLO: «Desbloquear todo: sin
  materiales ni planos» (también `GS.has_blueprint`) (`SFX.settings.dev_free_build`; `GS.build_has/build_pay` en colocar, obras, mejoras, `GS.craft/can_craft` y
  `station.start`; comerciar y el fuego no cambian; los niveles se respetan),
  nivel del jugador (`set_level`), registro de errores, mostrar FPS y motor gráfico.
- Estaciones: `scripts/ui/station_screen.gd` (diseños `docs/diseno_est_*.jpg`): pestañas por categoría
  (`"cat"` en la receta o según el tipo), cantidad (`station.start(id, n)`), obras por fases, generador,
  recolector y reparar. Posiciones fijas: no usar HFlowContainer (sospechoso de colgar el móvil).
  Iconos de tarjeta y vistas grandes de los diseños de estaciones: `assets/icons/recetas/` y
  `assets/icons/preview/` (`tools/iconos/recetas.py`). Iconos de cabecera en `assets/icons/estaciones/` (recortes `tools/iconos/estaciones.py` o render
  `tools/station_icons.tscn`).
- Personaje (`character_model.gd`; jugador y vecinos con el cuerpo C, ver abajo): piezas por articulación que `merge_parts()` convierte en UNA malla con
  `Skeleton3D` (piel continua); las animaciones mueven los Node3D de `j` y `_sync_pose()` los copia al esqueleto.
  Signos (frente = -Z): muslo/brazo `+x` = hacia delante, rodilla siempre `<= 0`, codo siempre `>= 0`,
  tronco `-x` = inclinarse hacia delante, cabeza `+x` = mirar arriba, pie `+x` = punta arriba.
  Capturas de revisión: `tools/character_sheet.tscn -- <dir> ref` (y `clips <nombre...>` para ver animaciones).
  Medidas del hombre sacadas de `docs/diseno_personaje.jpg` (frente/perfil); su piel, pelo y bóxer llevan la
  textura `assets/characters/superviviente.png` (`tools/iconos/personaje.py`: sombras y cara del dibujo como
  factor sobre el color elegido).
- Animaciones: captura de la Universal Animation Library (Quaternius, CC0, `third_party/ual/`) pasada a nuestras
  articulaciones con `godot --headless -s res://tools/bake_anims.gd` -> `assets/characters/animaciones.res`
  (46 clips). `CharacterModel.pose(clip, t, peso, solo_estas)`; andar/correr/agacharse/golpe/reposo las mezclan.
- Fabricación: `docs/fabricacion.md` (tablas generadas de `data/recipes.json` con `python3 tools/fabricacion.py`). A mano solo lo básico (≤6 recetas, hay
  test); lo demás en bancos. Pantalla `scripts/ui/craft_screen.gd` (hereda estilos de `station_screen.gd`).
- Hoja de ruta y estado: `README.md`. Manual técnico completo en PDF (para otra IA): `docs/Supervival_manual_tecnico.pdf`,
  se regenera con `python3 tools/manual/generar_manual.py` (hacerlo tras cambios grandes).
- Fuego y energía de estaciones: `"burns": true` (cocina, destilería) = fuego propio en `station.fuel` (`DB.bal("stove_fuel")`);
  `"power": true` = gasta el del generador. Consumibles con `"empty"` devuelven el envase; `"throw": true` (molotov)
  se lanza con `world.throw_at()` (`scripts/world/fire.gd`); `type: trap` se coloca con `world.place_trap(i)` (`trap.gd`).
- Movimiento: `physics/common/physics_interpolation` activada; el mundo va con interpolación OFF y el jugador,
  criaturas y rocas lanzadas ON. La cámara y el minimapa siguen `player.get_global_transform_interpolated()`.
  Tras teletransportar al jugador: `reset_physics_interpolation()`.
- Caducidad: `"spoil"` (segundos) en la comida -> `"rot"` (unix) en cada montón; `GS.spoil(array)` la pudre (mochila en
  `GS.tick`, cofres en `world`). Recursos con `"hand_ok": false` piden su herramienta (`resource_node.missing_tool()`).
- Listas con dedo: `station_screen._input` desplaza `_scroll_box()` arrastrando (los ScrollContainer van con
  `MOUSE_FILTER_IGNORE`; los botones miran `dragged` para no contar el arrastre como toque).
- Con cualquier ventana abierta (`hud.any_panel_open()`) se ocultan joystick y botones y no hay acción; Atrás cierra.
- Mapa y caminos (`docs/mapa_y_caminos.md`): mapa en papel por código `tools/mapa/mapa.py` (piezas I-III cosidas);
  tramos entre zonas en `data/routes.json` construidos por `RouteBuilder.build(root, tramo, semilla_visita)`
  (pasillo con fronteras naturales + paredes invisibles, decorado repetido en MultiMesh, puntos de cambio por visita).
  Fotos: `tools/route_shots.tscn -- /tmp/caminos` y láminas con `tools/mapa/laminas_caminos.py`.
- Viaje: trozos de mapa (`GS.map_pieces`, objetos `type: map_piece` que no entran en la mochila) desbloquean zonas
  (`"piece"` en `world_map.json`/`maps.json`). Viaje rápido gasta `GS.travel_energy` (`DB.travel_energy_cost`);
  "Ir andando" pone `GS.current_map` = id del tramo y `GS.route_from`. El HUD recorta el mapa con `MAP_VIEWS`
  (mismos rectángulos que `VISTAS` en `mapa.py`). Capturas de la fase 1: `tools/fase1_shots.tscn -- /tmp/fase1`.
- Picar y talar: `CharacterModel.animate_chop(t, "pickaxe"|"axe")` (claves `CHOP_KEYS`, la librería no trae ese gesto) y
  `grip_tool(herramienta, peso)` para cogerla por el mango; revisar con `tools/character_sheet.tscn -- <dir> chop`.
  Sin la herramienta no se saca a la mano ni hay gesto: solo el aviso. Recoger a mano: `animate_pickup(t, "ground"|"waist")`
  (`"pick": "waist"` en el recurso para cogerlo a la altura de la cintura, como el arbusto); `character_sheet ... pickup`.
- Registro: `GS.trace("...")` apunta en `user://logs/godot.log` (file logging + flush activados); el usuario lo ve en
  Ajustes > REGISTRO DE ERRORES (partida actual y anterior) y nos manda captura. Los cambios de zona pasan por
  `world._change_zone()` (pantalla «Cargando…» y apunte en el registro). Vigilante de cuelgues: `GS.mark(GS.STEP_*)` en cada
  parte del bucle; un paso de ≥0,7 s apunta «tirón de N ms en: …» y un hilo aparte apunta «CUELGUE: … parado en: …» si no
  avanza un fotograma en 4 s (y «vuelve a moverse tras N s»). Mientras carga una zona `GS.loading` (lo cierra `GS.loaded()`).
  Una partida con cuelgue se copia a `user://logs/cuelgue.txt` (`GS.keep_hang_log()`) y el visor la enseña aunque se abra el
  juego varias veces; cada minuto `world.health_line()` apunta fps/memoria. Partida larga simulada:
  `godot --headless --fixed-fps 60 res://tools/soak.tscn -- <mapa> <minutos>`.
  En el Adreno 735 del usuario la imagen se congelaba (el juego seguía: se oía andar; el vigilante no veía nada porque Godot
  seguía «dibujando»). Se arregló con calidad BAJO (sin MSAA): por eso en el móvil con OpenGL el MSAA va siempre apagado
  (`GS.msaa(...)` en todos los viewports y `msaa_3d=0` en project.godot). Queda el ajuste Motor gráfico VULKAN (de prueba),
  que escribe `user://override.cfg` (`application/config/project_settings_override`) y vale al reiniciar.
- Casas de los caminos (`RouteBuilder.house(..., layout)`, `LAYOUTS`): se entra por la puerta; dentro, `world._update_houses()`
  esconde "Tejado" y "Alto" (van aparte del `Builder.merge`, meta `no_merge`). Muebles = Marker3D con meta "tipo"
  (contenedores de `containers.json`); su contenido se recuerda en `GS.route_loot` un día (`house_refill_seconds`).
- Zonas de la parte II (`maps.json`): `"settlement"` (La Atalaya: empalizada, torres con `Npc` arquero, casas sin saqueo;
  `scripts/world/settlement.gd`), `"camp"` (Base Centinela: valla con tramo caído; `Settlement.build_camp`), `"houses"`
  ([distribución, x, z, giro, pared, tejado] con muebles registrables), `"stations"` (puestos de comerciante: estaciones con
  `"trader": true`, recetas con `time 0`, `"trust"` y `"trust_gain"`; `GS.trust`), `"water"` (círculos de agua honda/poco
  honda e islotes; `world.water_depth`, `GS.can_dive()` = ropa con `"dive"`). Fotos: `tools/zone_shots.tscn -- <dir> <mapa> [x,z…]`.
- Borde de zona: `world._check_zone_edge` abre el mapa (`hud.open_map`) y aparta al jugador un paso.
- Construir (botón casa, `hud._refresh_build_menu`) = solo piezas del refugio (`structures.json`). Bancos, estaciones y el
  cofre se construyen desde Fabricar → pestaña «Estaciones» (`craft_screen.station_cards()`, CONSTRUIR emite
  `build_requested` y el HUD abre el modo construir). Las estaciones con varios niveles se mejoran en su ventana: pestaña
  «Mejorar» (entrada `kind: upgrade`, `station.upgrade()`, `station.unlocks_at(n)`); una receta de nivel superior muestra
  MEJORAR y lleva a esa pestaña.
- Fabricar: tocar un material abre una ventanita (`craft_screen.show_tip(k)`, `sources_text(id)`: se recoge / se fabrica /
  lo sueltan / se encuentra). Las tarjetas no llevan icono del banco; las recetas de banco dicen SE HACE EN SU BANCO.
- Hoguera: arde (`"burns"`) con su propia tabla `"fuel"` en stations.json (troncos 2,5 s, carbón 20 s; carne asada = 10 s
  → 4 troncos o medio carbón) y `"fuel_max"`. `"fuel_speed": {"carbon": 0.5}`: el fuego de carbón (`station.coal`) cocina en
  la mitad de tiempo (`station.cook_time()`); con troncos, tiempo normal.
- Almacenaje: baúles, estanterías y armarios se fabrican en el banco de trabajo (pestaña «Almacenamiento», también en Fabricar;
  los de madera con nivel 1, los reforzados y metálicos con nivel 2; diseños `docs/diseno_est_almacen_*.jpg`) como objeto
  `type: storage` con `"place"`, y se colocan desde la mochila (`world.place_furniture`, modo construir pagando el mueble).
  En `stations.json` llevan `"item"` (no salen en Estaciones; al desmontar vuelve el mueble entero) y `"storage"` (huecos).
  `station.is_chest()` = tiene `storage`. El antiguo taller `almacenamiento` ya no existe: `base.REMOVED` devuelve su coste.
- Armas (`docs/armas.md`): banco de armas con 3 niveles (cuerpo a cuerpo / arcos / fuego). A distancia: `"ranged"`,
  `"ammo"`, `"mag"`, `"reload"`, `"rate"`, `"range"`, `"pellets"`+`"falloff"`, `"noise"`, `"casing"`+`"eject"` (shot|reload),
  `"recover"` (flechas). Cargador en `GS.hand["mag"]`; `world.shoot(t)` ("" / "jam" / "empty"), `world.drop_pile()` (montón
  de casquillos = bolsa con `pile`), `player._update_ranged()` (apunta, dispara al mantener, recarga sola), animación
  `CharacterModel.animate_aim` (clips Pistol_*). Modelos: `scripts/world/weapon_models.gd` (mano e iconos);
  fotos con `tools/gun_shots.tscn` y `tools/character_sheet.tscn -- <dir> aim`. Apuntar: criaturas (animales incluidos),
  tocar una la elige (`world.pick_aim`/`aim_lock`, aro), sin objetivo dispara hacia delante, `hud.reload_chip` recarga al tocarlo.
  Capturas de construir y apuntar: `tools/build_aim_shots.tscn -- <dir>`.
- Guardado: cada cambio en la mochila se guarda en <3 s (`world._dirty`) y también al perder el foco (Android cierra
  la app sin dar tiempo a PAUSED).
- Reaparición lenta: `"respawn": [mín, máx]` (segundos reales) en un grupo de criaturas de `maps.json`; se guarda en
  `GS.dead_until[mapa]` y sigue contando con el juego cerrado. El refugio la usa para que casi no haya infectados;
  su noche lleva `"chance"` (probabilidad de que lleguen).
- Misiones y vecinos de La Atalaya (`docs/misiones.md`): `data/missions.json` (fetch/bring), `GS.mission_state/accept_mission/
  deliver_mission`, `hud.open_dialog(npc)` (Npc «Hablar»), objeto `fetch` en un bulto con bengala (`world.spawn_mission_items`).
  Casas del poblado de madera (`RouteBuilder.house(..., wood=true)`, `"props"` decorativos en LAYOUTS); casa grande `casa_lider`
  con la jefa y defensores. En La Atalaya no hay armas de fuego: torres con arco/ballesta (`Npc.weapon`), el armero no vende balas.
  Muebles del poblado = contenedores `atalaya|p<n>`; baúl propio `baul_atalaya` (`"keep"`, nunca caduca).
  Casa grande de dos plantas (`"upper"` en LAYOUTS, `RouteBuilder.floor_at`, nodos `Planta2`/`Alto2`). La moneda se llama
  «Moneda de La Atalaya» (id `vale_atalaya` por compatibilidad con partidas guardadas).
- Caballos (`docs/misiones.md`): cuadra en La Atalaya (`Settlement.build_stable`), `GS.horse` (alforjas, barras, where/mounted),
  `Horse` (follow/stall), `HorseModel`, `scripts/ui/horse_screen.gd`, `hud._horse_box`; montado: `player` + `animate_ride`.
  Base Centinela: recinto de supervivientes con `CampGate` que se abre al limpiar la base (`GS.cleared`), sargento infectado.
  Vecinos: `Npc.WORK_PROPS` (tocón, yunque…), muebles decorativos con colisión (`RouteBuilder.PROP_SOLID`).
- Poblados cerrados y encuentros (`docs/misiones.md`): puerta `TownGate` (cerrada con confianza 0; `world._town_guard` avisa y
  dispara), encuentros `data/events.json` (`world._spawn_events`, `GS.event_check/event_fail/event_done`), aliados `Ally`
  (`scripts/world/ally.gd`: flee/fight/wait/follow/safe/leave; los infectados también les atacan: `creature.prey`/`_choose_target`),
  escoltas `"guards"` en misiones (`world._spawn_escorts`, `GS.guard_died`, `GS.mission_trust`), misiones `clear`
  (`GS.mission_kill`) y `rescue` (`world._spawn_rescues`, `finish_rescue`), ventana `hud.open_speech(role, nombre, título,
  texto, [[botón, Callable]])`. En tests los encuentros solo salen con `GS.test_events = true`; un test suelto:
  `SOLO=test_encuentros godot --headless res://tests/test_runner.tscn`.
- Villamuralla (parte III): `settlement.style = "hormigon"` (muro, torres con fusil, casas de ladrillo), layouts `carcel`,
  `farmacia`, `armeria`; moneda `ficha_villamuralla`; puestos `armero_villamuralla` y `botica_villamuralla`; `Npc.make_model(role)`
  aplica el `"tint"` de LOOKS (uniformes). El trozo III lo da la misión `senales_oeste` de La Atalaya.
- `RouteBuilder.prop` nombra los muebles `Mueble_<tipo>_<n>` (únicos para buscarlos).
- Puertas de los poblados con botón (`TownGate`: can_interact con confianza, `action_icon` puerta_abrir/puerta_cerrar,
  `interact_reach`; se cierra sola al alejarte). `player.action_info` usa `action_icon()` del objetivo si lo tiene.
- Chatarreros (`docs/misiones.md`): criaturas con `"human"` y `"shoot"` (`creature._ranged_ai/fire_at/has_line_to`,
  `"static"` = vigía de torre), coche blindado `ArmoredCar` (`scripts/world/armored_car.gd`, modelo `VehicleModels`),
  asedios (`type: defend`, `world._check_siege/_update_siege/_spawn_wave`), exploraciones con emboscada (`explore`,
  `_spawn_ambushes/_update_ambush`), escoltas vip (`escort`, `_check_arrivals`, `GS.fail_mission`), `kill_kind`,
  `piece`. El trozo III está en el coche de mando del asedio de La Atalaya (restos `restos_blindado`, se recuerdan en
  `missions[id].wreck`). Zona `desguace` con `RaiderTown.build` ("raider_town"); grupos de criaturas con `"area"` y
  `"on_towers"`. Los Npc arqueros tienen `hp/take_hit/died`. Ojo en tests: llamar a un método de un nodo ya liberado
  cuelga Godot (señal 11): los arqueros de La Atalaya matan lo que se acerque a la empalizada.

- Asaltos al refugio (`docs/estructuras.md`): `"raid"` en maps.json (refugio), `world.start_raid(night)/_update_raid/_check_raid/
  _raid_abandon/raid_status`, `GS.raid` ({next, count, won}); tras `asedio_chatarreros` y nivel 10. En tests solo con
  `GS.test_events`. Piezas con vida: `structure.take_hit/repair/max_hp/damaged`, `base.destroy/repair/repair_all/damaged_list`,
  modos `repair`/`repair_all`. Coche `ArmoredCar.rams` embiste; criaturas `breaker` golpean la pieza que les corta el paso
  (`creature._find_wall/_break_wall`). Valla `kind: spikes` (sin cimiento, `structure.prick`). Puesto de vigía: estación con
  `"watch"` (`station.is_watch/watch_stat`, `guard` = Npc `vigia` con `ammo_src`; virotes en `station.fuel`). Fotos:
  `tools/asalto_shots.tscn -- <dir>`. Test suelto: `SOLO=test_asalto_refugio`. Torreta casera: `"watch": {"turret": true}` →
  `Turret` (`scripts/world/turret.gd`, cabeza = nodo "Cabeza" con meta `no_merge` en el modelo), dispara por encima de las paredes.
- Búnker (`docs/zonas.md`): plantas `bunker_1..3` en maps.json con `"bunker"` (cuadrícula de texto, leyenda en `scripts/world/bunker.gd`)
  e `"indoor"` (`daynight.indoor`, sin viento/lluvia en `SFX`, sin borde de zona). `KeyDoor` (tarjeta, abierta un día en `GS.cleared`),
  `BunkerStairs` (escaleras y escotilla `"bunker_hatch"` de la Base Centinela), `world.go_floor(zona, sitio)`. Criaturas de la
  cuadrícula con `"exact": true`. Fotos `tools/bunker_shots.tscn`; test `SOLO=test_bunker`.
- Perro (`docs/misiones.md`): `GS.dog` ({name, coat, health, stay, down, dug}), `Dog` (`scripts/world/dog.gd`: hurt/follow/stay/down/
  track, grupo "ally" salvo herido), `DogModel` (pose en `_rig`), `world._spawn_dog/_maybe_hurt_dog/dog_track/dog_found/dog_stay`,
  `hud.open_dog` (retrato con `open_speech("perro", …)`). Sonidos `ladrido`/`gemido` (al final de `tools/sonidos/generar.py`).
  Test `SOLO=test_perro`; fotos `tools/perro_shots.tscn`.
- Caravana (`docs/misiones.md`): `GS.caravan_today/caravan_routes/caravan_offers` (por día real, sin guardar), estación `caravana`
  (trader sin `town`, `"rotate"`; recetas con `"offer"` filtradas por `station.offer_today`), `world._spawn_caravan/_caravan_rumor`,
  Npc `buhonero`. DESARROLLO: `GS.dev_dog_next` / `GS.dev_caravan_next`. Test `SOLO=test_caravana`; fotos `tools/caravana_shots.tscn`.
- Puerto (`docs/zonas.md`): `"harbor"` en maps.json (`Harbor.build`: playa, muelles, barco con borda/puente con choque, faro,
  barcas; `"fish"` = `FishSpot`), agua por rectángulos `"sea"`/`"sea_shallow"`/`"dry"` en `world.water_depth`; `_free_spot` evita el
  agua. Pesca: `world.fish_action/_update_fishing/_reel/stop_fishing/fish_status`, herramienta `"tool": "rod"`. Barco por dentro =
  plantas `barco_bodega`/`barco_maquinas` con `Bunker.build` (`a` ahogado, `C` capitán, `M` motor, `"boxes"`, `"vault"`), escotilla
  `"hatch_style": "barco"`. Ojo: los materiales de `Builder.mat` se comparten (duplicar antes de cambiar color o alfa).
  Test `SOLO=test_puerto`; fotos `tools/puerto_shots.tscn`.
- Estación de tren (`docs/zonas.md`): `"railyard"` en maps.json (`RailYard.build`: vías, toperas, andén, volcados, vagones),
  `Locomotive` (`scripts/world/locomotive.gd`, nodo en la puerta de la cabina; `refresh()` según la fase), `GS.rail`
  ({stage, fuel, at}, `rail_repair/rail_refuel/rail_fixed`), fases en maps.estacion > `"train"` > `"stages"`, piezas con
  `"rail_stage"` (no salen si ya están puestas), `world.train_dialog/_train_repair/train_go` (usa `go_floor`), Npc LOOK
  `maquinista`. `"needs_train"` en un mapa = cortado hasta arreglar el tren (`_travel_block`, mapa del HUD, caravana).
  Test `SOLO=test_estacion`; fotos `tools/estacion_shots.tscn -- <dir>` (también la Central).
- Central Nuclear: `"plant"` (`NuclearPlant.build`), `"radiation"` ({base, spots [x,z,r,dosis]}; `world.rad_at`,
  `_update_radiation`, `rad_status`), `GS.rad`/`rad_rate`/`rad_tick`/`rad_protection` (`"rad"` en la ropa), `GS.has_geiger()`
  (herramienta `"tool": "geiger"`), consumible `"rad_cure"`. Criaturas `"regen"`/`"regen_delay"` y `"rad_hit"`; mutantes en
  `Infected.KINDS` (llagas con `_glow`). Sótano `central_reactor` (`m`/`A` en la cuadrícula, `"hatch_style": "reactor"`).
  `world.here_id()` sube por la cadena de `"up"` de las plantas. Test `SOLO=test_central`.
- Valdecruces (`docs/zonas.md`): `"town"` (`GhostTown.build`: calles, plaza, barricadas, autobús, campanario), distribución
  `iglesia`, criaturas `perro_salvaje`/`rata` (mallas en `Builder.creature_mesh`). `"cycle"` en el mapa + `"horde": true` en
  grupos: `world.town_empty/horde_left/_check_town_cleared/_town_refill_check/town_status`, `GS.cleared["vacio|<mapa>"]` =
  hora a la que se llena (`world.town_key`). Tren con `"dests"` (lista) en el `"train"` de cada zona; `world.train_label`.
  Test `SOLO=test_valdecruces`; fotos `tools/valdecruces_shots.tscn -- <dir>`.
- Arcos (`docs/armas.md`): `"draw"` (s) en el objeto; `player.draw_t/draw_len/draw_progress/_fire` (se tensa manteniendo pulsado y
  dispara al soltar si está a tope; soltar antes no hace nada), línea roja en el botón (`TouchButton.charge`/`set_charge`, la pone
  `world._process`), pose `CharacterModel.animate_bow` + `reach_left(objetivo, peso)` (IK de dos huesos de la mano izquierda) y
  cuerda/flecha con `WeaponModels.set_draw(raíz, d, montada, mano)` y `nock_global`. Fotos: `tools/bow_shots.tscn -- <dir>` y
  `tools/character_sheet.tscn -- <dir> aim arco_recurvo`.
- Puerta del refugio: la hoja ("Hinge" en `Builder.structure_mesh`) lleva meta `no_merge`; si se funde con el marco no gira.
  La vista de la izquierda de las estaciones va quieta (sin girar). La caja de suministros ya no se fabrica (su mueble sigue).
  Coger un caballo de la cuadra lo pone en `world.horse_node` (si no, no se podía montar hasta cambiar de zona).
- Escenas cortas del personaje: `player.play_scene(clip, s)` (quieto; clip de la librería o "escuchar" = mirar alrededor) y
  `player.say(texto, s)` (bocadillo Label3D, `saying()`). Muerto con trozo de mapa: `container._new_map_piece()` →
  `world.map_piece_scene` (se agacha, «Vaya, parece una parte del mapa», luego abre). `GS.map_news` = trozo sin explicar:
  `hud._show_map_news()` al abrir el mapa (botón ENTENDIDO).
- Avisos de encuentros: `"alert": {zone, say, mission}` en events.json → `world._event_alerts/alert_scene` (sonido `gritos`),
  `GS.event_alert_due`, marca `GS.events["aviso|<id>"]`; misiones `type: "event"` (`"event"`: se cumplen solas en
  `GS.event_done`). `"needs": {"visited": zona}`. Nico (rescate_atalaya) solo en la arboleda y tras pisar La Atalaya.
- Generador: fases con `motor_pequeno`, `alternador`, `deposito_combustible`, `tubo_escape` (coches, garajes, camiones y el
  montón `motores_desguace` del Desguace, que siempre trae un motor). Pared de hormigón armado: `"style": "ladrillo"` →
  `Builder.brick_mat()` (textura triplanar de ladrillos grises). Choque de paredes más grueso que el dibujo (refugio 0,5 m;
  casas `RouteBuilder.WALL_PAD`). Sin botón de esquivar (`hud.dodge_button` = null; `player.dodge()` sigue).
- Pantalla de carga: `scripts/ui/loading_screen.gd` (`hud.show_loading(texto, zona)`, trozo del mapa en papel, consejos de
  `info.json > tips`); al llegar a una zona `world._warmup()` pausa y dibuja una vez cada material (fotos `tools/carga_shots.tscn`).
- Granja (`docs/estructuras.md`): estaciones con `"farm"` (`make`, `bonus`, `every`, `max`, `faster_with`, `sting`); comida en
  `"fuel"` = raciones (`station.fuel`); `station.stock/stock_t`, `farm_update/farm_next/harvest`. Pozo = `"water": true` +
  `"no_rain"` (`is_collector`). Gallinas y enjambres se compran al mercader de La Atalaya. Test `SOLO=test_granja`.
- Accesorios de armas (`docs/armas.md`): `type: mod` (`mod` = hueco, `fits`, `*_mult`), en `GS.hand["mods"]`; `GS.hand_stat`,
  `mod_mult`, `mount_mod`, `unmount_mods`. Munición especial: `"ammo_alt"` en el arma, `GS.load_ammo/loaded_ammo`
  (`hand["ammo"]`), `"dmg_mult"`, `"burn"` (`world.ignite_at`, fuego `quiet`) y `"pierce"`. `GS.add_stack` conserva las armas
  con accesorios. Test `SOLO=test_accesorios`.
- Clima: `GS.weather_front()` (normal/ola_frio/ola_calor cada `front_seconds`), `GS.storming()`, `forced_weather/forced_storm`
  en tests; `world._update_weather` pone `GS.cold/GS.heat` (ropa `"warm"`/`"cool"`, `near_fire()`), truenos y relámpagos
  (`daynight.flash`), `weather_status()`. Test `SOLO=test_clima`.
- Rendimiento: ajuste `quality` = "auto" (`world.update_auto_quality`, `auto_level`, `SettingsScreen.quality_now()`),
  `world.apply_view_ranges` (visibility_range en lo pequeño), `creature._anim_now` (animar a saltos y sin sombra lejos).
  `tools/perf_zonas.tscn` (también en CI, al resumen del trabajo). APK: solo arm64 y `docs/*` fuera.
- Vibración: ajuste `vibration` = "no" | "en silencio" (por defecto) | "siempre"; `SFX.phone_silent()` mira el modo de timbre
  con `AndroidRuntime`.
- Inventario: `GS.sort_slots/merge_stacks`, `GS.FILTERS`, `inventory_screen.set_filter`; cofre `station.store_all/take_all/
  sort_storage` (`hud.chest_buttons`). Mapa: `GS.map_marks`, `hud.place_map_mark/map_to_paper`; objetivos
  `hud.refresh_objectives` + `GS.objective_line`. Música: `SFX.music_for(zona)` (`"music"` en maps.json para fijarla).
  Test `SOLO=test_mejoras`; fotos `tools/mejoras_shots.tscn`.
- Firebase: `Cloud` (`scripts/autoload/cloud.gd`, config en `info.json > firebase`), `docs/firebase.md`.
- Balance: `python3 tools/simular_progresion.py` → `docs/balance.md` (avisos de recetas imposibles, niveles vacíos).
- Vigía contratado: la torre `puesto_vigia` (nivel 10) va vacía; `"hire"` (24 h, 50 de confianza, 50 monedas del pueblo) →
  `station.hire(town)`, `hired_until/hired_from`, `hire_check()` cada segundo desde world. Torreta: nivel 50, fase con `subfusil`,
  dispara balas de 9 mm. Casquillos: van solos a la mochila (`world.keep_casings`), ya no caen al suelo. Las balas del arma
  salen en el botón de acción (`hud.reload_chip` oculto). Con arma en la mano la mano de «Abrir/Coger» solo sale pegado
  (`interact_range_armed`). Puertas del refugio giran con tween (`structure._apply_door(true)`, sonido `puerta`).
- Habilidades (`docs/habilidades.md`): `data/skills.json`, `GS.skill_ranks/skill_mult/skill_up/structure_cost/max_health`,
  pantalla `scripts/ui/skills_screen.gd` (`hud.open_skills`, tocar el nivel). Test `SOLO=test_habilidades`.
- Huerto con huecos: `station.plots` (`plant/harvest_plot/fertilize/_refresh_plants`), semillas `"seed"` en items.json,
  plantas silvestres con `"extra"` (semillas) en resources.json. Casquillos: ya NO salen al disparar; se encuentran en
  ropero/mesilla/aparador. Buffs: `GS.buffs` + `buff_mult` (adrenalina = id `estimulante`). Accesorios a la vista:
  `DB.stack_icon(montón)` (iconos de los accesorios encima) y `WeaponModels.add_mods` (`MOUNTS`) en la mano.
- Historia (`docs/misiones.md` > Historia por actos): misiones `"solo"` (`visit`/`pieces`, `GS.solo_tick`), `"needs_trust"`,
  `"after_n"`, `"hurt_guard"` en emboscadas, `"trust_other"`. Créditos `GS.credits` (recompensa `"creditos"`, asaltos al refugio
  dan `"credits"`); reiniciar habilidades cuesta `reset_cost`. Planos: `"blueprint"` en recetas, objetos `type: blueprint`,
  `GS.blueprints/has_blueprint/learn_blueprint` (en tests todos aprendidos salvo `GS.test_blueprints`). Reglas de fabricación
  en `docs/fabricacion.md`, comprobadas por `tools/simular_progresion.py`.
- Logros (`docs/logros.md`): `data/achievements.json`, `GS.stats` (contadores) / `GS.ach` / `GS.friends`, `GS.ach_check()` cada
  segundo (plata 1 crédito, oro 5, amigos 5 cada uno), `stat_add/stat_mark/ach_value/ach_need`. Ventana
  `scripts/ui/achievements_screen.gd` (`hud.open_achievements`, botón LOGROS en Habilidades). Invitaciones:
  `Cloud.invite_code/set_invited_by/validate_invite/count_friends/sync_friends` (solo con Firebase). Test `SOLO=test_logros`.
  En pruebas se empieza con los 3 trozos de mapa: el test fija `GS.map_pieces = 1`.
- Suelo (`scripts/world/terrain.gd`): UNA malla con shader (manchas, capa de tierra, charcos, grano por posición en el mundo);
  temas en `data/terrains.json` (`"terrain"` en maps.json; si no, `Terrain.theme_from_color(ground)`; caminos: `camino_<bioma>`).
  Nada de parches planos superpuestos a la misma altura: daban destellos (z-fighting). Cámara con `near = 0.5`.
  Se siguen gastando 200 números del rng (zonas) y 5×L/6 (caminos) donde iban los parches para no mover árboles.
- Talud de los caminos (`RouteBuilder._bank`, `bank_height`, `BANK_FOOT/BANK_BACK`): terraplén a la izquierda con musgo, rocas y
  choque en el pie; se corta junto a las casas de la izquierda; `"bank": false` en el tramo lo quita. Recursos y criaturas no salen dentro.
- Online listo para lanzar: permiso de internet en export_presets (hay test), copia automática (`Cloud.auto_backup`, ajuste
  `cloud_auto`, cada 20 min si cambió), `cloud_reports` (cuelgues), `Cloud.check/ago/delete_cloud`, fila «Borrar mis datos de la nube».
  `Cloud.configured()` es false con `GS.testing` (salvo `Cloud.test_net`). Política de privacidad en `info.json > legal`.
  Propuestas de suelo `prop_<zona>` en terrains.json con detalle (`"scatter"`: matas, piedras, hojas, pinocha, juncos, cascotes
  en MultiMesh por trozos de 16 m con visibility_range); fotos antes/propuesta: `tools/terreno_shots.tscn -- <dir> [zona…]`.
- Fase BETA: sello en el HUD (`hud.beta_badge`, `open_beta("novedades"|"fallo"|"encuesta")`, `scripts/ui/beta_screen.gd`) y en la
  pantalla de carga; `data/novedades.json` (AÑADIR UNA ENTRADA CON CADA TANDA DE CAMBIOS; la primera se abre sola una vez),
  `Cloud.send_report/send_feedback/screenshot` (reglas `reports`/`feedback` en docs/firebase.md), encuesta tras 3 h (`stats.play_s`).
- Búnker de la Base Centinela: incursión de 24 h desde la primera puerta y luego se repone entero (`GS.bunker_*`, `SOLO=test_bunker_ciclo`).
- Tutorial guiado (`scripts/ui/tutorial.gd`, `hud.tutorial`, datos `data/tutorial.json`, estado `GS.tutorial` {step, done, seen}):
  pasos de los primeros minutos (objetivos walk/item/gain/built/panel/station/info, aro en el botón del HUD y flecha 3D sobre el
  recurso) y consejos de primera vez `zona:<id>`, `estacion:<id>`, `sistema:<clave>` (`tutorial.tip(clave)`). **CADA VEZ QUE SE
  AÑADA O CAMBIE ALGO, ACTUALIZAR data/tutorial.json** (el test exige consejo por zona y por estación). En tests va apagado salvo
  `GS.test_tutorial`. «Repetir» en Ajustes. `SOLO=test_tutorial`.
- Mina (`docs/zonas.md`): plantas `mina_1`/`mina_2` con `Bunker.build` (nuevos `n` minero, `F` capataz, `v`/`V` vetas de `"veins"`/
  `"rich"`, `w` derrumbe → `world._update_caveins`, `x` vagoneta, `"timber"`), boca en el túnel de la Cantera (`hatch_style: mina`).
  `SOLO=test_mina`.
- Juego con un amigo (`scripts/autoload/coop.gd`, autoload `Coop`): salas `/rooms/<código>` en Firebase, estado ~6/s por HTTPClient
  keep-alive (`_Conn`), `Companion` (`scripts/world/companion.gd`) en `world.update_companions`, mensajes rápidos `Coop.say`,
  regalos `Coop.gift/claim_gifts` (acción «Regalar» en la mochila), ventana `scripts/ui/coop_screen.gd` (`hud.open_coop`, botón
  JUGAR CON AMIGO). Validar invitación jugando juntos 10 min (`Cloud.validate_invite_with`, reglas en docs/firebase.md).
  En tests: `Coop.fake = {}` (base de datos en memoria) y una segunda instancia de coop.gd. `SOLO=test_cooperativo`.
  Anfitrión (`Coop.is_host`, `host_uid`) con `Coop.cfg` (`CFG_DEFAULT` todo apagado: public, ff, storage no|mirar|si, build;
  `set_cfg`, filas en coop_screen), hasta `MAX_PLAYERS` = 4, salas públicas en `/lobby` (`update_lobby/list_lobby`). Invitado: usa el
  progreso del anfitrión (`SHARED`, `apply_progress`; lo suyo en `backup`, `Coop.own(k, v)` en `GS.to_dict`, `_restore_own` al salir),
  no acepta/entrega misiones (cobra con `meta/done`, bajas con req `kill`). Zona en el estado = `Coop.zone_key()` ("refugio@<uid>").
  Visitar refugio ajeno: `GS.visit_base` + `world._visiting` (la foto de `Coop.bases`, `world.save` no pisa el tuyo), estaciones con
  `remote_owner/remote_mode` (cofres por req `take`/`put`, lo cogido llega como regalo), construir manda req `build`
  (`base.place_remote`, o `Coop.pending_builds` si no estás en tu refugio). Viajar con gente: `world.travel_to` → `Coop.propose_travel`,
  ventana `world._on_vote` → `answer_vote`, `_check_vote` pone `go` y todos hacen `world.travel_now`. Al entrar: `host_seen` →
  `world.goto_host`. Fuego amigo: `Companion.interact` → `Coop.hit` → `world.hurt_player`. Mapa: `hud._refresh_map_refuges`.
  Peticiones rápidas: `Coop.send_req` las mete en `_outbox` y viajan en el estado (`rq`); `apply_players` las hace una vez (`_handled`).
  Criaturas comunes: el anfitrión manda `mb` (`world.mob_states`, `creature.net_id/net_state`); el invitado con el anfitrión en su zona
  (`Coop.mobs_from_host`) aparta las suyas (`creature.park/unpark`) y monta copias (`world.sync_mobs`, `creature.puppet/net_apply/
  _puppet_update`; golpes → `mhit`; las del anfitrión atacan a los `Companion` del grupo `coop_target` → `mob`). Refugio visitado al
  día: `bv` (hash de la foto subida) → `Coop._check_visit_base` → `world.load_visit_base` (`base.clear_all`). Obras ajenas: req `bop`
  → `Coop.apply_bop` con `GS.remote_apply` (gratis y sin devolver). `GS.save_game(w, keep_map)`, `GS.visit_pos`, `go_floor(id, at, visit)`
  (`Vector3.INF` = donde lo dejaste), `world._unstick()` al cargar el refugio. Ojo: Godot enciende `_physics_process` al entrar en el
  árbol aunque se llamara `set_physics_process(false)` antes (la valla de pinchos lo comprueba dentro).
- Eventos (`docs/eventos.md`): `Calendar` (`scripts/world/calendar.gd`, hora local; tests con `GS.forced_date`), evento semanal
  (horda/convoy/fiebre), fin de semana cooperativo, mega horda (`MegaHorde`, `world.start_mega/_update_mega/_finish_mega`,
  `GS.siege`, puesto `provisiones`, adarve `Settlement.walk_spec`, construir en el pueblo con `base.town` + `data/build_masks.json`
  de `tools/scatter_mask.tscn -- --build`, informe `scripts/ui/siege_report.gd`) y gran mercado (`Market`, `GS.market`,
  `world._market_setup/market_stall_dialog`, recetas con `"limit"`). Ventana `scripts/ui/events_screen.gd` (`hud.open_events`).
  Tests `SOLO=test_eventos`, `SOLO=test_mercado`.
- Música por capas (`tools/sonidos/musica.py`, OGG estéreo 32 kHz, sin bancos externos): piezas de exploración por tipo de
  zona (`SFX.PIECES`, `music_for`) con silencios entre piezas (`SFX.GAP`, `music_piece`, `music_gap`); capas en bucle
  `musica_tension` / `musica_combate` según `SFX.threat` (lo pone `world.threat_level()` cada segundo: 1 = algo te ha visto a
  <22 m, 2 = 4 o más, jefe a <30 m, asedio, asalto o mega horda); avisos `aviso_peligro` y `victoria`. Grillos también en
  musica.py (generar.py ya no guarda la música ni los grillos). `SFX._stream` prefiere `.ogg`. Test `SOLO=test_musica`.
- Librería de animaciones 2 (Quaternius, CC0, `third_party/ual2/UAL2_Standard.glb`, huesos del maniquí de Unreal): `tools/bake_anims.gd`
  hornea las dos librerías (`SOURCES`) en `animaciones.res` (88 clips). Infectados comunes: `Zombie_Idle_Loop`/`Zombie_Walk_Fwd_Loop`/
  `Zombie_Scratch` con desfase propio (`creature._anim_seed`); muerte: `creature.start_dying(free_after)` (clip `Hit_Knockback`, animales de
  lado; `DEATH_FALL/HOLD/SINK`, sin choque; `revive()` lo deshace); jugador: combos `player.SWINGS`/`PUNCHES` (`animate_swing(t, clip)`),
  golpe recibido `Hit_Chest`/`Hit_Head` de cintura arriba (`_hit_t`), muerte `Death01`. Test `SOLO=test_animaciones2`.
- Caché de pieles (`CharacterModel._skin_key/_skin_cached/_skin_store`): montar la piel era el ~89 % de la carga de una zona. Firma md5 de
  huesos y piezas (4 decimales) → memoria (48), horneadas `assets/baked/personajes/` (`tools/bake_personajes.tscn`, CI las rehace antes de los
  tests; test `SOLO=test_cache_personajes` avisa si no valen) y `user://cache_personajes/` (80). Si cambias la forma del cuerpo o la ropa,
  vuelve a hornear (`godot --headless res://tools/bake_personajes.tscn`).
- Cuerpo C (`scripts/world/cuerpo_c.gd`, `CuerpoC`): jugador, vecinos, compañero y vistas previas (`design = true`) llevan la malla
  Superhero de Universal Base Characters (Quaternius, CC0, `third_party/ubc/`, con `.gdignore`) adelgazada; los infectados, ver abajo
  (`design = false` = cuerpo de piezas de siempre, solo herramientas y tests). Recursos en `assets/characters/cuerpo/` (`sh tools/cuerpo/preparar.sh
  [texturas 2048]`: `adelgazar.py` + `importar.gd` + `texturas.py`). Las animaciones mueven nuestras 15 articulaciones y
  `CuerpoC.apply()` copia su giro (respecto al reposo, con alineación de la pose T) a los huesos de Unreal; `fit()` pone las
  articulaciones en las medidas del cuerpo (la mano del arma cae en `hand_r`). Ropa: ver abajo; mochilas y sombrero de paja siguen siendo piezas en las articulaciones
  (`COVER` rapa el pelo bajo gorra/casco/gorro). Piel/ojos con shader de tinte (`tint : source_color`), pelo con
  `albedo_color`. Peinados `CuerpoC.HAIR_M/HAIR_F`. `CuerpoC.enabled = false` vuelve al de piezas (`bake_anims.gd` lo usa).
  Test `SOLO=test_cuerpo_c`; capturas con `tools/character_sheet.tscn` y `tools/survivor_shots.tscn`.
- Infectados con el cuerpo C (fase 2): `"body"` en `Infected.KINDS` → `CharacterModel.infected` → `CuerpoC.infect()` funde piel visible, ropa con
  jirones, ojos, cejas y pelo en UNA malla (`Infectado`, ~5000 triángulos) con un material (`infected_material`). Claves: `build` (delgado |
  normal | musculado), `torn`, `belly`, `bald`, `eye` (malla) y `blood`, `rot`, `wounds`, `relief`, `wet` (material). El color va en los vértices
  (alfa 1 = piel, 0,5 = ropa, 0 = ojos y pelo). Mallas ligeras en `assets/characters/cuerpo/infectados/` (`preparar.sh`) y máscara
  `mascara_<m|f>.png` (`tools/cuerpo/infectado.py`: R sangre, G manchas, B venas y ojeras, A heridas; su .import lleva `fix_alpha_border=false` y va con `git add -f`: .gitignore tapa los .import).
  La malla usa la caché de pieles: si cambias cómo se funde, sube `CuerpoC.INFECTED_VERSION` y vuelve a hornear. Lo que tiene bulto (placas, púas,
  llagas) se pone en `Infected.dress` apoyado con `cuerpo.surface()`. En OpenGL los colores van en sRGB y en Vulkan en lineal: en shaders
  propios usar `source_color` u `OUTPUT_IS_SRGB`. Fotos: `tools/infectados_shots.tscn -- <dir> [tipo… | mundo]`. Test `SOLO=test_infectados_cuerpo`.
- Ropa del cuerpo C (fase 3): `tools/cuerpo/ropa.py` corta cada prenda sobre la piel de cada cuerpo (pose T: cada corte es un plano; `torso`,
  `pantalon`, `pie`, `pieza` = bolsillo o tapeta en relieve, `banda` = puño o bajo, `cuello`, `ala`) y `exportar_ropa.gd` la pasa a
  `assets/characters/cuerpo/ropa/<sexo>[_<complexión>]_<prenda>.res`; con botas se usa `<prenda>_bota` (pernera por dentro). Todo dentro de
  `preparar.sh`. `CuerpoC.wear/garment`, `cloth_material` (alfa del vértice 1 = se tiñe con el color de la prenda, 0 = color fijo). La piel lleva en
  UV2 qué prendas la tapan (`CuerpoC.HIDE`, un bit cada una; NO reordenar sin volver a montar) y el shader la encoge debajo (`worn`). Prenda nueva: función
  en `prendas()`, su id en `HIDE` (y en `INFECTADOS` si la llevan ellos), rehacer y hornear. En los cortes usar `entre(g, a)`, no `abs`: con el valor
  absoluto se pierden triángulos. Fotos: `tools/ropa_shots.tscn -- <dir> [cerca <n>…]`. Test `SOLO=test_ropa`.
- Iconos 3D con acabado pintado: `tools/item_render.tscn` (shader `PAINTED`: grano, vetas, tonos de lámina; la ropa con prenda de verdad se
  renderiza del personaje con solo esa prenda, `_garment`) y luego `python3 tools/iconos/recortar.py --pintar <dir>/*.png` (oclusión, luz de arriba,
  contorno). Sonido de toque: ajuste `tap_sound` (`SFX.TAP_SOUNDS`; `SFX.play("clic")` elige `clic_madera`/`clic_suave`/`clic`). Peinado `media`
  (corto de mujer) = `Hair_Long` cortado por `importar.gd._bob`.
- Hojas y cabezas con perfil: `WeaponModels._slab(raíz, contorno, medio_grosor, color)` (contorno 2D, x = hacia delante = -Z,
  más fino en el filo con `_halves`/`_taper`; `_crescent` para picos). Las herramientas (`WeaponModels.TOOLS`: hachas, picos,
  machete, lanza) salen de ahí en la mano (`Builder.tool_mesh`) y en los iconos (`item_render`, de frente). Test `SOLO=test_modelos_herramientas`.
- Sigilo sin indicadores: `creature` solo sabe de ti si te ve (de frente, `has_line_to` cada 0,3 s) o te oye (`noise_radius`); si te pierde
  va a `_last_known`, busca `search_time` s y lo deja. Resumen al volver: `GS.away/away_from` ("seen" en la partida), `station.away_lines`,
  `world.away_lines/_away_report`, `hud.open_away` (más de `away_min` s; en tests solo con `GS.test_away`). `SOLO=test_ausencia`.
- Cadenas de producción: aserradero (tablones x2, vigas) y fundición (acero x2, varillas, `pieza_mecanica`); el simulador permite repetir
  en el banco mejorado (`MEJORA` en `tools/simular_progresion.py`). Títulos y marcos: `title`/`frames` en achievements.json,
  `GS.title_id/frame_id/titles_unlocked/frames_unlocked`, `Coop.my_state` lleva `tt`/`fr`, `achievements_screen.open_look`.
- Misiones nuevas (`docs/misiones.md`): tipos `repair` (por fases: `"repairs"` en maps.json, `GS.repairs/repair_do/repair_done`,
  `RepairSpot` = quien lo pide, `world.repair_dialog/sail_to`; estaciones con `"needs_repair"`) y `choice` (`options`, `GS.mission_choose`,
  `hud.open_choice`); `time_limit` (`GS.mission_time_left`, fracasa en `solo_tick`); `needs` {visited, dog}; recompensas `perro_*`
  (`GS.dog_learn/dog_has`: olfato, piel_dura). Ofertas que rotan por puesto: `GS.caravan_offers(día, estación)` (`"rotate"`).
  Test `SOLO=test_misiones_nuevas`.
- Trepador (`"climb"` en creatures.json): `creature._try_climb/_update_climb` salta la pieza del refugio que le corta el paso (sin choque,
  arco de `climb_height`) en vez de romperla. Guardián del reactor (`"rods"`, `"rod_heal"`): `G` en la cuadrícula de `central_reactor`,
  barras `Y` → `ReactorRod` (`scripts/world/reactor_rod.gd`, «Romper barra»), `creature._update_rods` le cura y dibuja el chorro;
  rotas en `GS.cleared["barras|<mapa>"]` ({t, list}, `rods_reset_seconds`). Tests `SOLO=test_trepador`, `SOLO=test_central`.
- Escenas (`data/escenas.json`, ver su `_doc`): `Cutscene` (`scripts/world/cutscene.gd`) con pasos cam/say/anim/walk/title/shake/sound/slow/tint/fx;
  `world.play_cutscene(id, ctx)` (una vez salvo `repeat`; `GS.scenes_seen`), `queue_scene` (espera a que no haya ventanas; `GS.pending_scene`
  tras recargar zona), `cine_focus/cine_zoom` en la cámara, `cine_fx`, `GS.cine` congela criaturas, `hud.cine_show/show_boss_title/flash_tint`
  (tocar = saltar). Jefes: `world.boss_seen/boss_died` (`jefe_<tipo>`, `muerte_<tipo>` o `muerte_jefe`). Ajuste `scenes` (todas/solo jefes/ninguna).
  En tests solo con `GS.test_scenes`. Gestos de cintura arriba que no paran: `player.gesture(clip, s)` (comer, cofres, fabricar, nivel).
  Consecuencias de misiones: `"sets"` (claves de `GS.cleared`, p. ej. el aguador detenido). Test `SOLO=test_escenas`.
- Con arma en la mano: `world.hand_target` (lo que se coge o abre al alcance normal) y botón de la mano `hud.grab_button`
  (`refresh_grab`, `player.grab_held`); botón de recargar `hud.reload_chip` (icono `ui/recargar.svg`, sale si al cargador le faltan balas).
  `hud.mission_label` ya no se ve (repetía OBJETIVOS y pisaba el estado verde); se sigue rellenando.
- Motín en el Penal (`docs/eventos.md`): `PrisonEvent` (`world.prison`, `data/prison.json`), zona `penal` (`Prison.build`, casas
  `armeria_penal/modulo_celdas/despacho_alcaide/almacen_penal`, `"no_travel"`), contenedores `"loan"`/`"needs"`/`"mesh"`/`"flare"`,
  `GS.downable/downed/went_down`, `GS.prison`, `GS.dev_prison_solo`, ajuste DESARROLLO `dev_prison_any` (motín con un solo jugador en la sala, sin límite diario), `GS.outfit_tints()` (prendas con `"tint"`), estaciones de mapa con
  `"level"`, `creature.shot_mult/slow_t/mesh`, `hud.show_join` (aviso al entrar alguien en la sala, `Coop._join_notice`). Test `SOLO=test_penal`.
  Pabellón de dos plantas: layout con `"side_doors"`, `"upper"."windows"`, `"rooms"`/`"links"` (`NavRooms`, `world.nav_goal`,
  `creature._nav_detour/_floor_y`, `world.floor_y_for`; el estado del jugador lleva la altura en `p[3]`) y `"barricades"`
  (`PrisonEvent.Barricade`). Botón ¡LISTOS! a la izquierda del minimapa; botones sobre la zona del joystick van en el grupo `"joy_block"` (`joystick._blocked`).
  Verja perimetral con boquetes (`PrisonEvent._build_fence/fence_goal`, `Barricade.style` puerta|ventana|verja, `intact`, `gate`),
  tapiar con tiempo y gesto (`_work`, `work`/`work_cost`/`hp` en prison.json), ventanas bajas `"low_windows"` en LAYOUTS (antepecho que choca; se saltan: `PrisonEvent._update_windows`, `player.vault/vaulting`, `creature.vault`), taller
  `taller_motin` (`"all"`: `DB.recipes_for` + `station.is_workshop`, al momento; pestañas `station_screen.WORKSHOP_TABS/ORDER`; filas de pestañas sin límite: `_wrap_tabs`, `_tabs_more`), sirena `sirena`. Suelos de LAYOUTS: cada trozo 3 mm
  más alto (los solapes no parpadean). Apuntar: `player.aim_facing/_aim_hold` (mira al objetivo andando; el 1.er tiro espera `AIM_READY`). Paredes paran balas: `world.shot_wall(desde, hasta)` (en `shoot` y en el autoapuntado; la verja entera y lo pegado a ti no cuentan). Enemigos con ×1,5 de vida (infectado 70). Esquivar: `creature._steer/_blocked_dir/_check_stuck` (rayo a la cintura cada 0,2 s, abanico por el mismo lado; atascado = bordea 1,3 s). Tapiar = martillazos `gesture`, moverse corta, se paga al terminar; invitado: `_pending/_update_pending/_pending_done`. Sin bolsas de los muertos en el penal. Caído = tumbado y quieto (no hay clip de gatear). `fire.burn` no quema copias (`puppet`).
- Minas (`docs/armas.md`): objetos `type: trap` con `"mine"` (damage, radius, cone, stun, trigger, arm, remote, max, edge) → `trap.gd`
  (`item`, `armed`, `explode`, grupo "mine"), `MineModels` (`scripts/world/mine_models.gd`, también iconos en item_render), `world.explosion`
  (radio/cono, `shot_wall` para no atravesar paredes, a ti `mine_self_mult`, ruido, cadena, `_explosion_fx`), `detonate/remote_charges` y
  `hud.detonate_button`. Colocar trampas = modo construir `"trap"` (`world.place_trap` → sombra, `trap_spot/_update_trap_place/_confirm_trap`,
  giro de 45°). Sonido `explosion` (generar.py). Test `SOLO=test_minas`.
- Motín en grupo: avisos `barr` con la barricada en `"b"` (¡`send_req` pisa `"i"` con el id de la petición!). Trampas compartidas:
  el invitado pide `trap`/`untrap`/`det` (`PrisonEvent.trap_remote/untrap_remote`, `world.detonate_for`); el anfitrión manda `tr`
  (id, x, z, giro, objeto, armándose, `placed_by`) y `bx` (explosiones, `note_boom`); el invitado monta copias (`trap.replica`,
  `_apply_traps`) y ve/sufre la explosión con `world.explosion_seen`. `_clear_bags` al entrar en el penal.
- Gritona: `creature._scream` suena `chillido` (voz de mujer, generar.py) y avisa una sola vez cada `SHRIEK_EVERY` s para todas
  (`static var _last_shriek`); las demás llaman igual en silencio. Test `SOLO=test_gritona`.
- Segunda planta: el forjado de las casas con `"upper"` es un `StaticBody3D` "Forjado" en la capa `RouteBuilder.SHOT_LAYER` (1 << 9):
  `shot_wall` y `creature.has_line_to` lo miran, nadie choca con él. En `shot_wall` lo bajo y pegado a ti (caja ≤1,2 m con el borde por
  debajo del arma: antepecho de ventana, sacos) no para la bala (`_low_shape`): se dispara por las ventanas, también desde arriba.
  `trap_spot` usa `floor_y_for` (trampas arriba). Motín: nivel (`levels`, `PrisonEvent.set_level`, `pe.lv`), `world._reset_penal`,
  `_become_follower`. Gestos a la sala: `player.net_anim()` → `"an"` en `Coop.my_state` → `Companion._apply_anim/_animate_actions`
  (apuntar, disparo, golpe/talar/recoger, gesto, escena, agachado). Test `SOLO=test_penal_plantas`.
- Motín: oleada de inicio (`start_wave`, `set_start_wave`, `pe.sw`). Caminos: `NavRooms.next_point` (Dijkstra, ventanas caras, pasa el
  umbral) + `world.outdoor_goal` (esquinas de las casas, puertas) + `creature._nav_commit`; atascos con `tools/atascos.tscn` (docs/eventos.md).
  Recargas con ruidos por arma: `"reload_sfx"` → `player.RELOAD_SEQ` (sonidos `rc_*`, docs/armas.md).
- Sonido (megarevisión, `docs/sonido.md`): `python3 tools/sonidos/auditar.py [--ganancias]` (usos, faltan/sobran, volumen, silencios,
  parecidos; escribe `data/ganancias_sonido.json`, que `SFX` suma a cada sonido). `tools/sonidos/sonidos2.py` = recargas por arma
  (`rc_pist_*`, `rc_fus_*`, `rc_sub_*`, `rc_rev_*`, `rc_esc_*`, `rc_bas_*`, `rc_cer_*`, `rc_bal_*`), toques `toque_*` (por defecto «gota»,
  `tap_v` migra) y abrir/cerrar (`SFX.open_sound/close_sound`, `"open_sfx"` en containers.json manda; `hud.open_station`/`close_panels`),
  puertas `puerta_madera/puerta_cerrar`, `verja`, `escotilla`, `cerradura`. `SFX.play_at(id, pos)` baja con la distancia a `SFX.listener`
  (lo pone world); 16 voces, `SAME_MAX`/`SAME_GAP`, limitador en el bus Efectos.
- Con arma en la mano: el botón grande es la MANO (fijo, `hud.refresh_grab`; en gris si no hay nada) y el del arma va encima
  (`hud.grab_button` = `hud.weapon_button()`); `world.find_target` con arma no pone cofres ni recursos como objetivo (van a `hand_target`).
  Iconos de armas con accesorios renderizados: `assets/icons/items/mods/<arma>__<huecos ordenados con +>.png` (`item_render.tscn` con
  «pistola__cargador+mira», luego `recortar.py --pintar`); `DB.stack_icon` los prefiere.
- Mapa: la capa de chinchetas (`hud._map_pins`) va con `MOUSE_FILTER_IGNORE` salvo con el botón «Marcas» (`hud.pin_button`,
  `set_pin_mode`, icono `ui/chincheta.svg`); si no, se comía los toques de las zonas. Chinchetas rojas en `_draw_pins`.
