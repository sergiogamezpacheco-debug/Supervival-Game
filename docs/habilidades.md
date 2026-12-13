# Habilidades del superviviente

Datos en `data/skills.json`; lógica en `GS` (`skill_points/skill_up/skills_reset/skill_mult/structure_cost`);
pantalla `scripts/ui/skills_screen.gd` (se abre tocando el nivel del HUD; punto rojo si hay puntos sin gastar).

- **Puntos**: 1 cada 2 niveles (`points_every`). REINICIAR HABILIDADES los devuelve todos, gratis.
- Cada habilidad tiene 5 rangos:

| Habilidad | Por rango | Dónde se aplica |
|---|---|---|
| Constructor | −8 % de tiempo | `station.recipe_time` (fabricar, cocinar, cultivos) y lo que tarda una semilla del huerto |
| Carpintero | −8 % de materiales | `base.place_cost` y `upgrade_cost` de las piezas del refugio (cada material redondeado, al menos 1) |
| Luchador | +7 % de daño cuerpo a cuerpo y +6 % de vida máxima | `GS.hand_damage`, `GS.max_health` |
| Tirador | +5 % de daño a distancia y −6 % de recarga | `GS.hand_damage` (armas a distancia), `player.start_reload` |
| Explorador | −10 % de energía al viajar y −6 % de gasto al correr | `DB.travel_energy_cost`, `GS.stamina_drain` |

Iconos en `assets/icons/habilidades/` (render 3D de `tools/item_render.tscn -- <dir> fibra hab_constructor ...`).
