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
