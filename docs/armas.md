# Armas, munición y duración

Todo sale de `data/items.json` (armas y munición), `data/recipes.json` (banco de armas, horno y armero de La Atalaya)
y `data/balance.json`. Código: `GS.hand_ranged/mag/reload_hand/use_round/jam_chance`, `world.shoot()`,
`world.drop_pile()`, `player._update_ranged()`, modelos en `scripts/world/weapon_models.gd`.

## Banco de armas (3 niveles, se mejora en su pestaña MEJORAR)

| Nivel | Qué desbloquea | Mejora |
|---|---|---|
| 1 | Cuerpo a cuerpo elaborado | obra en 2 fases |
| 2 | Arcos, ballesta, flechas y virotes | 4 acero, 8 tornillos, 4 cuerdas (nivel 14) |
| 3 | Armas de fuego y munición | 8 acero, 6 placas de metal, 12 tornillos, 4 lingotes de cobre (nivel 22) |

## Cuerpo a cuerpo

| Arma | Daño | Duración | Especial |
|---|---|---|---|
| Cuchillo de combate | 26 | 120 | rápido (×0,7 entre golpes); golpe por sorpresa ×5 |
| Maza con pinchos | 40 | 110 | empuja más |
| Lanza de acero | 36 | 90 | +0,9 m de alcance |
| Hacha de guerra | 48 | 80 | lenta (×1,35) |
| Espada artesanal | 44 | 100 | algo más rápida (×0,9) |

## A distancia

Con un arma a distancia en la mano se apunta solo al enemigo más cercano dentro de su alcance; mantener
pulsado dispara a su ritmo. El cargador va dentro del arma (`"mag"` en el objeto de la mano) y la munición
suelta en la mochila. Al vaciarse recarga sola; sin nadie a tiro el botón dice RECARGAR.

| Arma | Munición | Cargador | Daño | Alcance | Recarga | Ruido | Duración | Casquillos |
|---|---|---|---|---|---|---|---|---|
| Arco recurvo | flecha | 1 | 30 | 12 m | al momento | 3 m | 60 | flecha recuperable 60 % |
| Arco compuesto | flecha | 1 | 42 | 15 m | al momento | 3 m | 90 | flecha 60 % |
| Ballesta | virote | 1 | 60 | 16 m | 1,6 s | 4 m | 80 | virote 50 % |
| Pistola 9 mm | 9 mm | 12 | 32 | 14 m | 1,4 s | 22 m | 300 | al disparar |
| Revólver | 9 mm | 6 | 48 | 15 m | 2,2 s | 26 m | 350 | al recargar |
| Escopeta recortada | cartucho | 2 | 16 × 7 | 6 m | 1,6 s | 30 m | 150 | al recargar |
| Escopeta de corredera | cartucho | 6 | 14 × 6 | 9 m | 2,8 s | 30 m | 250 | al disparar |
| Subfusil (ráfaga) | 9 mm | 25 | 18 | 13 m | 2,0 s | 26 m | 500 | al disparar |
| Fusil de asalto (ráfaga) | fusil | 30 | 30 | 20 m | 2,4 s | 34 m | 600 | al disparar |
| Rifle de cerrojo | rifle | 5 | 110 | 28 m | 3,0 s | 36 m | 300 | al disparar |

- Escopetas: el daño baja con la distancia hasta el 35 % al límite de su alcance.
- El blindaje del frente (acorazados) también para las balas.
- El ruido atrae a los infectados de alrededor (agachado, un 40 % menos).

## Munición y casquillos

Cada disparo deja caer su casquillo (85 %, `casing_keep`) en un montón junto al jugador; los montones cercanos
se juntan y se recogen como una bolsa. Revólver y recortada sueltan los casquillos al recargar.
Las flechas y virotes quedan junto al objetivo según su probabilidad.

| Munición | Nueva (banco de armas 3) | Con casquillos viejos |
|---|---|---|
| 10 balas 9 mm | 1 lingote de cobre, 1 plomo, 2 pólvora | 10 casquillos 9 mm, 1 plomo, 2 pólvora |
| 6 cartuchos | 1 lingote de cobre, 2 plomo, 2 pólvora | 6 cartuchos vacíos, 2 plomo, 2 pólvora |
| 10 balas de fusil | 2 lingotes de cobre, 1 plomo, 3 pólvora | 10 casquillos de fusil, 1 plomo, 3 pólvora |
| 5 balas de rifle | 1 lingote de cobre, 1 plomo, 3 pólvora | 5 casquillos de fusil, 1 plomo, 3 pólvora |
| 6 flechas | 2 troncos, 2 fibra, 2 clavos (nivel 2) | — |
| 5 virotes | 2 troncos, 3 clavos (nivel 2) | — |

Plomo: 3 de chatarra → 2 en el horno. Pólvora: carbón y azufre en el banco de armas.
También se encuentran balas y casquillos en la base militar (armero, cajas, taquillas, camiones) y los soldados
infectados sueltan algunos; el armero de La Atalaya vende balas, cartuchos, flechas y la pistola.

## Duración

- Cada golpe o disparo gasta 1 de duración; a 0 el arma se rompe.
- Por debajo del 30 % (`jam_below`): las armas cuerpo a cuerpo pegan un 20 % menos (`worn_melee_mult`) y las de
  fuego pueden encasquillarse (hasta un 15 % al final, `jam_max`), lo que hace perder 1,2 s sin gastar la bala.
- Se reparan en el banco de armas (solo armas) o en el banco de trabajo, con parte de los materiales de su receta
  según lo gastadas que estén.

## Apuntar y recargar (controles)

- Con un arco, una ballesta, un arma de fuego o un molotov se apunta a la **criatura más cercana a tiro**, animales
  incluidos (conejos y ciervos también se cazan a distancia). Un aro bajo ella marca a quién apuntas.
- **Tocar otra criatura** en la pantalla la elige como objetivo (`world.pick_aim(pos)` → `world.aim_lock`, aro rojo) mientras
  siga viva y a tiro. Si está lejos avisa de que te acerques.
- **Arcos: hay que tensarlos.** Mantén pulsado el botón de acción: la mano monta la flecha y tira de la cuerda
  (`CharacterModel.animate_bow` + `reach_left`, IK de la mano al culatín; `WeaponModels.set_draw` dobla la cuerda y enseña la
  flecha) y el borde del botón se llena con una **línea roja** (`TouchButton.set_charge`, `player.draw_progress()`). Al llegar a
  la fuerza máxima (`"draw"` en el objeto: 0,8 s el recurvo, 1 s el compuesto) se queda tenso y la flecha sale **al soltar**;
  soltar antes o un toque rápido no dispara (`player.draw_t` vuelve a 0). La ballesta va cargada y dispara al pulsar.
- **Sin objetivo** también se dispara: hacia donde miras (`world.shoot(null, player.facing())`); da a la primera criatura que
  haya en la línea (`_first_on_line`) y las flechas caen al final del tiro.
- **Icono del arma** (encima del botón de acción, `hud.reload_chip`): muestra el cargador y las balas que llevas, su borde es lo
  que queda en el cargador (o el avance de la recarga). Tocarlo recarga (`hud.reload_pressed()` → `player.start_reload()`, que
  devuelve "", "lleno", "sin munición" o "recargando"). Al vaciarse, recarga solo.

## Accesorios y munición especial

Se fabrican en el banco de armas nivel 3 (pestaña «Accesorios») y se montan con el arma **en la mano**: en el inventario,
tocar el accesorio → MONTAR. En el arma equipada, DESMONTAR los devuelve todos a la mochila. Se guardan con el arma
(`GS.hand["mods"]`, también al pasar por el cofre).

| Accesorio | Hueco | Efecto | Armas |
|---|---|---|---|
| Silenciador | silenciador | ruido ×0,35, daño ×0,9, sin fogonazo y sonido `disparo_silenciado` | pistola, subfusil, fusil, rifle |
| Mira telescópica | mira | alcance ×1,4 | pistola, revólver, subfusil, fusil, rifle, ballesta |
| Cargador ampliado | cargador | cargador ×1,6 (pistola 19) | pistola, subfusil, fusil |

Munición especial (`"ammo_alt"` en el arma): en el inventario, tocarla → CARGAR. Vacía el cargador (lo que había vuelve a la
mochila) y lo llena con la especial; cuando se acaba vuelve sola a la normal.

- **Cartucho incendiario** (escopetas): daño ×0,8 y el suelo arde donde da (`"burn"`: radio 1,4 m, 4 s, 8/s).
- **Bala perforante** (fusil y rifle): daño ×1,3 y atraviesa al primero para dar al de detrás (×0,6).

## Recarga
Ruidos por tipo de arma (`"reload_sfx"` en items.json: cargador, revolver, bomba, basculante, cerrojo, ballesta) → `player.RELOAD_SEQ`
([parte de la recarga, sonido]): suenan a lo largo de la recarga (`_reload_sounds`), más juntos si la habilidad la acorta. Sonidos `rc_*`
y `tensar` (arco) al final de `tools/sonidos/generar.py` (metal que choca, roce y muelles; usa scipy).

## Minas

Objetos `type: trap` con `"mine"` en items.json. Se colocan como en el refugio (modo construir `"trap"`: sombra 1,6 m
delante, giro de 45° en 45°, Colocar) y tardan `arm` s en armarse (piloto verde fijo; luego parpadea).

| Mina | Banco | Salta | Daño | Alcance |
|---|---|---|---|---|
| Mina casera | Banco de trabajo (nivel 20) | Al pisarla (`trigger` 1 m) | 150 (todo hasta `core` 1,5 m), aturde 1,5 s | 3 m alrededor |
| Mina de metralla | Banco de armas (nivel 22) | Al pisarla | 110 (todo hasta 3 m) | Cono de 90° y 6 m hacia la flecha |
| Carga con detonador | Banco de electrónica (nivel 25) | Botón DETONAR (máx. 3 puestas) | 240 (todo hasta 2 m) | 4 m alrededor |

`world.explosion(pos, mine, fwd)`: todo el daño hasta `core` m y luego baja hacia el borde (`edge`), no pasa paredes (`shot_wall`) ni daña estructuras,
a ti te hace `mine_self_mult` (0,5), los infectados agresivos a `mine_noise` m van al sitio, y las minas que pille saltan en
cadena. Fogonazo, bola de fuego, humo, marca negra 25 s, sacudida y sonido `explosion`. También salen en el taller del patio.
