# Logros

Datos en `data/achievements.json`; lógica en `GS.ach_check()` (cada segundo desde `world`), contadores en
`GS.stats` (se guardan) y medallas en `GS.ach` (`{id: 0..3}`). Ventana `scripts/ui/achievements_screen.gd`
(botón LOGROS en Habilidades; `hud.open_achievements()`).

## Recompensas

| Medalla | Créditos |
|---|---|
| Bronce | 0 |
| Plata | 1 |
| Oro | 5 |
| Amistad | 5 por cada amigo validado (las medallas de Amistad no dan créditos aparte) |

`"tier_credits"` cambia la tabla para todos; `"credits"` en un logro la cambia solo para él; `"per_unit"` da
créditos por cada unidad nueva del contador (se apunta lo pagado en `GS.stats["paid_<id>"]`).

## Lista

| Logro | Bronce | Plata | Oro |
|---|---|---|---|
| Explorador | trozo II | trozo III | pisar las 14 zonas |
| Historia del valle | llegar a La Atalaya | asedio de La Atalaya | Asalto al Desguace |
| Amistad | 1 amigo | 3 amigos | 10 amigos |
| Constructor | 20 piezas | 20 mejoras a piedra | 20 a hormigón armado |
| Granjero | 50 cosechas | 250 | 1000 |
| Cazador de infectados | 100 | 1000 | 5000 |
| Matagigantes | 1 jefe | 2 jefes | todos (sargento, jefe chatarrero, mutante alfa, coloso) |
| Defensor | 1 asalto al refugio | 5 | 20 |
| Amigo de los pueblos | 50 de confianza con uno | 50 con los dos | 100 con los dos |
| Superviviente | 7 días jugados | 30 | 100 |
| Artesano | 100 fabricados | 500 | todos los planos |
| Pescador | 10 peces | 50 | 150 |
| Jinete | 1 km a caballo | 10 km | 50 km |
| Secretos del valle | 1 | 2 | todos (tren, reactor, sala de máquinas del barco) |

Contadores: `kills` y `bosses` (`world._on_creature_killed`), `fish` (`_reel`), `crafted` (`GS.craft` y
`station.collect`), `harvests` (huerto, huecos, gallinero y colmena), `built`/`upgrade_1`/`upgrade_2` (`base`),
`horse_m` (`world._track_ride`), `days` (fecha de cada día con el juego abierto), `secrets` (`GS.rail_fixed`,
llegar a `central_reactor` y `barco_maquinas`). `"n": "all"` se calcula en `GS.ach_need`.

## Amigos

- Cada jugador tiene un código de invitación de 6 caracteres (`Cloud.invite_code()`), que se copia desde la ventana.
- El amigo nuevo escribe ese código una vez (`Cloud.set_invited_by`; no vale el propio).
- Cuando tiene nivel `friend_level` (5) y lleva 10 minutos en la misma sala de juego con quien le invitó (`Coop.MIN_TOGETHER`),
  su juego escribe a la vez `/invites/<código>/<uid>` y `/validated/<uid>` (`Cloud.validate_invite_with`). Las reglas de
  Firebase comprueban que el que invitó está en esa sala con ese código y que esa cuenta no se ha validado antes.
- El que invitó cuenta las entradas (`Cloud.count_friends` → `GS.friends`) cada 5 minutos y al abrir los logros;
  `ach_check` paga 5 créditos por cada amigo nuevo.
- Sin Firebase configurado no se valida nada (la ventana lo dice).
