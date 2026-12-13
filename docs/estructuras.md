# Estructuras del refugio

Modelos según la lámina `docs/diseno_estructuras.jpg` (`scripts/world/station_models.gd`).
Datos en `data/stations.json`; recetas en `data/recipes.json`.

## Obra por fases

Las estructuras grandes se construyen en varias fases (`"phases"` en `stations.json`):
al colocarlas se paga la primera y quedan **en obra** (con andamio). Tocándolas se abre la lista
de fases con los materiales (tengo/necesito) y el botón **Añadir** para pagar la siguiente.
Cada fase enseña su parte del modelo. Desmontar una obra devuelve la mitad de lo pagado.

| Estructura | Fases | Qué hace |
|---|---|---|
| Banco de armas | Mesa de metal → Tornillo de banco y herramientas | Machete y pólvora |
| Recolector de agua | (de una vez) | Junta 20 de agua por hora, ×4 con lluvia. Se bebe de él |
| Secadero de alimentos | (de una vez) | 2 carne cruda → carne seca (llena 35, sin fuego) |
| Huerto | Cajón → Tierra y abono | Bayas, setas y fibra. Con recolector en el refugio, el doble de rápido |
| Mesa médica | (de una vez) | Vendas, botiquín (cura 60 y veneno), antídoto |
| Generador | Chasis → Motor y alternador (motor pequeño + alternador) → Depósito y escape (depósito de combustible + tubo de escape). Las piezas salen en coches, garajes, camiones militares y en el montón de motores del Desguace | Carbón (+5 min) o troncos (+1:30) de energía |
| Recicladora | Estructura → Tolva → Cinta y motor | Necesita energía: chatarra → componentes, hierro; componentes → cobre |

Las estaciones que ya había (carpintería, horno, hoguera) usan también los modelos de la lámina.

## Construir: mover, mejorar toda la casa y hormigón armado

- Tiers de cimientos y paredes: madera → piedra → **hormigón armado** (`cemento` del horno + `varilla_hierro` del banco de
  trabajo nivel 2); la puerta del último tier es de hierro reforzado.
- **Mejorar estructura** mejora la pieza apuntada; **Mejorar toda la casa** (`build_mode` `upgrade_all`,
  `base.upgrade_all_list/_cost/_check/upgrade_all`) sube de golpe todas las piezas del tier más bajo, pagando la suma.
- **Mover** (`move` → COGER → `moving` → DEJAR AQUÍ, con Girar): bancos, estaciones y muebles cambian de casilla con todo lo que
  llevan dentro y su trabajo en marcha (`base.move_station`, `station.set_rot`). Salir sin dejarlo lo deja donde estaba.
- El suelo se puede poner debajo de los muebles (suben con él). Una pared se puede poner junto a un mueble mientras no lo
  atraviese (`base._crosses_edge` con el tamaño de `Station.SIZES` y su giro): en paralelo sí, de través no. Lo mismo al
  colocar o mover un mueble junto a paredes.

## Asaltos al refugio: vida de las piezas, reparar, valla de pinchos y puesto de vigía

Tras rechazar el asedio de La Atalaya (`asedio_chatarreros` entregada) y con nivel 10, los **Chatarreros asaltan tu refugio**
(`"raid"` en `maps.json` → refugio; `world.start_raid/_update_raid/_check_raid`). El primero llega entre 20 y 40 min después;
los siguientes, cada 3-6 h reales (`GS.raid.next`), **de día o de noche** según la hora a la que toque. Hace falta tener al
menos 4 paredes, puertas o vallas. Nada más entrar en el refugio hay 45 s de margen.

- **Aviso** y 30 s de cuenta atrás («Asalto en N s» bajo las barras); luego «Asalto: quedan N».
- **De día:** un coche blindado (2 chatarreros y 1 tirador dentro) y 2 a pie; a los 45 s, 3 más por los lados.
- **De noche:** coche con escopetero, infectados atraídos por el ruido y una segunda oleada mezclada con una corredora.
- Entran por el lado más despejado de árboles (`_raid_side`); los puntos de `maps.json` están escritos desde el norte y se giran.
- **El coche** (`ArmoredCar.rams`) va hacia el centro de tus paredes y **embiste** (`ram_damage` 250 por golpe, marcha atrás y
  otra vez); su tripulación baja en el primer choque. Su torreta solo te dispara si te ve (las paredes tapan).
- **Los de a pie** (`creature.breaker`) que se topan con una pieza la golpean (`raid_wall_mult` ×2 de su daño) hasta romperla o
  hasta verte (puerta abierta, hueco). Los tiradores sin línea de tiro se acercan y también golpean.
- **Rechazado** (sin atacantes en pie): +160 PX y los restos del coche para registrar. **Si te vas o caes** en pleno asalto,
  rompen las 2 piezas más cercanas a su lado, dañan otras 4 a la mitad y se van (`_raid_abandon`).
- Ajustes → DESARROLLO → **Asalto al refugio: DÍA / NOCHE** lo lanza al momento para probarlo.

**Vida de las piezas.** Cada pieza tiene la vida de su tier (`hp` en `structures.json`); al recibir un golpe sale una barra
encima. A 0 se rompe (`base.destroy`): desaparece y deja un 25 % de su material en escombros. El daño se guarda con la partida
(`"hp"` en la pieza). Mejorar una pieza la deja con la vida completa.

**Reparar.** Construir → **Reparar** (la pieza apuntada) o **Reparar todo** (todas las dañadas, marcadas en verde). Cuesta la
mitad del material de la pieza en proporción al daño, al menos 1 de cada (`base.repair_cost`).

**Valla de pinchos** (`valla_pinchos`, kind `spikes`): va en un borde **sin necesitar cimiento** (en la tierra, delante de la casa).
Hiere a lo que la toca (`damage`) cada 1,2 s y cada pinchazo la gasta (`wear`). Los coches no se pinchan.

| Tier | Coste | Vida | Daño | Nivel |
|---|---|---|---|---|
| Valla de estacas | 6 troncos, 2 cuerdas | 260 | 12 | 6 |
| Valla de pinchos de hierro | 3 varillas de hierro, 2 placas de metal | 700 | 22 | 16 |

**Puesto de vigía** (`puesto_vigia`, Fabricar → Estaciones, nivel 10, tres fases: patas → plataforma y escalera → tejadillo):
torre de 3 m que se construye **vacía**. El vigía se **contrata** en su ventana (pestaña VIGÍA, `"hire"` en stations.json): en un
pueblo aliado con **50 de confianza**, por **50 monedas de ese pueblo** (La Atalaya o Villamuralla) y **24 h reales**; volver a
pagar alarga el turno y mientras dure no se contrata en otro pueblo (`station.hire/hire_block/hired/hire_check`, se guarda
`hired_until`/`hired_from`). Al acabarse se marcha. Es un **vigía con ballesta** (`Npc` rol `vigia`, `station.guard`) que dispara a infectados, animales hostiles y
Chatarreros a su alcance. **Cada disparo gasta un virote** que le dejas en su ventana (pestaña VIROTES, caben 40). Nivel 1:
18 m y 140 de vida; nivel 2 (chapas y tejado de metal, nivel 18): 24 m y 260. Si lo abaten, vuelve al regresar al refugio.
Los coches blindados le disparan primero.

**Torreta casera** (`torreta_casera`, Fabricar → Estaciones, nivel 50, tres fases: andamio de tubos → metralleta (un subfusil) y
mecanismo giratorio → escudo de chapa): arma a 2,8 m de altura que gira sola (`Turret`, `scripts/world/turret.gd`;
la cabeza es el nodo "Cabeza" del modelo, sin fundir) y dispara **por encima de tus paredes** a lo que se acerque.
**Cada disparo gasta una bala de 9 mm** (le caben 120). Nivel 1: 13 m, 14 de daño cada 0,4 s, 220 de vida; nivel 2 (escudo
remachado, mira y batería, nivel 55): 17 m, 20 cada 0,3 s, 360. No hace nada a los coches blindados, pero ellos le disparan:
rota, vuelve a funcionar al regresar al refugio. Las trampas de pinchos (`trampa_pinchos`) también sirven contra los asaltos.

Fotos: `xvfb-run ... res://tools/asalto_shots.tscn -- <dir>` y `tools/bunker_shots.tscn -- <dir>` (torreta).

## Granja

| Estación | Obra | Produce | Notas |
|---|---|---|---|
| Pozo (nivel 12) | brocal de piedra · polea y cubo | 60 de agua/hora (máx. 300), sin depender de la lluvia | agua sucia en botellas o beber; el huerto crece el doble de rápido |
| Gallinero (nivel 15) | corral · 3 gallinas | 1 huevo cada 30 min (máx. 10) y plumas (50 %) | come raciones del comedero: baya/seta 1, hortalizas 3 (caben 20) |
| Colmena (nivel 19) | caja de cuadros · enjambre | 1 miel cada 45 min (máx. 6) y cera (60 %) | con huerto en el refugio, un 40 % más rápido; sin antorcha en la mochila pican (−6) |

Las gallinas (4 monedas) y los enjambres (10) los vende el mercader de La Atalaya. Huevos fritos en la hoguera, flechas con
plumas (10 por tanda), antorchas de cera y tela encerada. Todo sigue con el reloj real aunque el juego esté cerrado.

## Huerto con huecos

El huerto tiene **4 huecos** (`"plots"` en stations.json). En la pestaña PLANTAR se pone una semilla en el primer hueco libre;
en HUECOS se ve cada uno (ABONAR mientras crece, RECOGER cuando está listo). Lo plantado se ve crecer en el cajón.

| Semilla | Tarda | Da | Llena |
|---|---|---|---|
| Bayas | 10 min | 3-4 bayas | 8 |
| Cebolla | 15 min | 3-4 cebollas | 12 |
| Zanahoria | 20 min | 3-4 zanahorias | 16 |
| Tomate | 30 min | 3-4 tomates | 24 |

Al recoger, 60 % de devolver una semilla. Abonar (una vez por siembra): compost −25 % de lo que queda, humus −50 %.
Las semillas se compran en La Atalaya (mercader) y Villamuralla (botica) o salen al recoger sus plantas silvestres
(arbusto de bayas, cebolla y zanahoria silvestres, tomatera) en las zonas y los caminos (`"extra"` en resources.json).
Las setas, la fibra y las hortalizas siguen siendo cultivos por receta.
