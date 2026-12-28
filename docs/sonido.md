# Sonido

Todo sintetizado por código (sin bancos externos), en `assets/audio/` (WAV 22 050 Hz mono; música OGG).

- `tools/sonidos/generar.py`: efectos de siempre (golpes, disparos, voces, ambiente…).
- `tools/sonidos/sonidos2.py` (numpy + scipy): recargas por arma con sus materiales (polímero, acero, latón, madera), toques de
  pantalla y abrir/cerrar. Cada sonido sale con el principio limpio, sin continua y con fundido al final.
- `tools/sonidos/musica.py`: música por capas.

## Revisión (`python3 tools/sonidos/auditar.py`)
Lista los nombres que pide el código (`SFX.play`/`play_at`, `RELOAD_SEQ`, `"sound"` en los datos), los que faltan y los que sobran,
y de cada archivo: duración, pico, volumen percibido (ventana de 300 ms más fuerte), silencio al principio, recortes y frecuencia
central. Avisa de lo que sonará demasiado fuerte o flojo sumando el volumen de cada llamada y de sonidos que se parecen demasiado.
Con `--ganancias` escribe `data/ganancias_sonido.json`: lo que hay que subir o bajar a cada sonido para que quede al volumen de su
tipo (`OBJETIVOS`: toques −24, pasos −26, golpes −19, recargas y abrir −20, disparos −16, explosiones −13, voces −16, avisos −18).
`SFX` lo suma en cada `play`. Rehacerlo tras cambiar o añadir sonidos.

## En el juego (`scripts/autoload/sfx.gd`)
- 16 voces; del mismo sonido como mucho `SAME_MAX` a la vez y nunca dos en menos de `SAME_GAP` s (una horda no satura).
- Limitador en el bus Efectos (varios disparos y una explosión juntos no distorsionan).
- `play_at(id, pos)`: lo que pasa en el mundo (criaturas, perro, vigías, torreta, coche, explosiones, paredes, puertas y verjas)
  baja con la distancia a `SFX.listener` (el jugador): entero hasta 4 m y nada pasados 45 m.
- Toque de pantalla (`"clic"`): Ajustes > Audio (gota por defecto, tecla, cristal, madera, suave, clásico, ninguno).
- Abrir y cerrar: `SFX.open_sound(id, datos)` según el nombre (cofre, taquilla/armario/coche = metal, mesilla/aparador = cajón,
  cajas y estanterías, cadáveres y bolsas = cremallera); `"open_sfx"` en containers.json manda. Al cerrar un cofre o algo metálico
  suena su cierre. Puertas del refugio `puerta_madera`/`puerta_cerrar`, portones `verja`, puertas con tarjeta `cerradura`,
  escotillas `escotilla`.
- Recargas: `"reload_sfx"` en el arma → `player.RELOAD_SEQ` (piezas repartidas a lo largo de la recarga).
