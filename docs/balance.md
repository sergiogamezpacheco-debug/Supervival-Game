# Balance y progresión (simulación)

Generado con `python3 tools/simular_progresion.py` a partir de `data/*.json`. Jugador medio en sesiones de 30 min:
recoge, fabrica, construye, mata algún infectado, descubre una zona por sesión y hace una misión cada dos.

## Tiempo hasta cada nivel

| Nivel | XP del paso | Minutos jugados | Sesiones |
|---|---|---|---|
| 2 | 30 | 1 | 0.0 |
| 5 | 135 | 9 | 0.3 |
| 10 | 585 | 60 | 2.0 |
| 15 | 1640 | 209 | 7.0 |
| 20 | 2525 | 471 | 15.7 |
| 25 | 4655 | 905 | 30.2 |
| 30 | 5685 | 1500 | 50.0 |
| 40 | 9985 | 3290 | 109.7 |
| 50 | 15365 | 5940 | 198.0 |
| 60 | 21795 | 9528 | 317.6 |
| 80 | 37690 | 19676 | 655.9 |

## Desbloqueos por nivel

| Nivel | Novedades |
|---|---|
| 1 | 31: cuerda, hacha_piedra, pico_piedra, lanza, antorcha, venda, carbon_hoguera, carne_asada … |
| 2 | 2: clavos, estación cofre |
| 3 | 5: tablon, tablon_pino, mango, garrote, estación carpinteria |
| 4 | 8: tela_resistente, camiseta, pantalon_tela, gorra, guantes, baul_madera, sombrero_paja, estación mesa_costura |
| 5 | 5: mochila, bloque_piedra, cana_pescar, gorro_lana, estación cantero |
| 6 | 7: carbon_horno, lingote_carbon, lingote_hierro, lingote_chatarra, clavos_hierro, estanteria_madera, estación horno |
| 7 | 2: carne_seca, estación secadero |
| 8 | 4: trampa_pinchos, placa_metal, armario_madera, estación gimnasio |
| 9 | 14: plato_cocinado, guiso_setas, conserva_carne, conserva_bayas, sal, tarro_esterilizado, conserva_carne_tarro, conserva_bayas_tarro … |
| 10 | 11: viga, tablon_aserradero, tablon_pino_aserradero, hacha_hierro, pico_hierro, cuero, chaqueta_piel, cofre_reforzado … |
| 11 | 3: agua_purificada, alcohol, estación destileria |
| 12 | 9: acero, machete, pantalon_cargo, botas, tornillos, traje_buzo, cuchillo_combate, estación banco_armas … |
| 13 | 9: compost, abono_organico, humus, compost_fibra, compost_carne, tierra, combustible, maza_pinchos … |
| 14 | 9: lingote_cobre, cultivo_setas, cultivo_fibra, cultivo_setas_abono, cultivo_hortalizas, lanza_acero, arco_recurvo, flecha … |
| 15 | 5: estanteria_industrial, hacha_guerra, huevos_fritos, flecha_plumas, estación gallinero |
| 16 | 5: mochila_excursion, venda_medica, botiquin, antidoto, estación mesa_medica |
| 17 | 1: espada |
| 18 | 10: acero_fundicion, varilla_fundicion, pieza_mecanica, componentes, chaleco, armario_metal, ballesta, virote … |
| 19 | 3: antorcha_cera, tela_encerada, estación colmena |
| 20 | 5: polvora, armario_reforzado, arco_compuesto, plomo, estación generador |
| 21 | 7: vendas_avanzadas, estimulante, molotov, acido, mascara_gas, pastillas_yodo, estación mesa_quimica |
| 22 | 14: reciclar_componentes, reciclar_hierro, reciclar_aluminio, reciclar_cobre, pistola, bala_9mm, recargar_9mm, traje_nbq … |
| 23 | 6: cable_cobre, circuito, circuito_avanzado, bateria, contador_geiger, estación banco_electronica |
| 24 | 1: revolver |
| 25 | 4: mochila_tactica, escopeta_recortada, cartucho, recargar_cartucho |
| 27 | 1: escopeta |
| 30 | 1: subfusil |
| 34 | 3: fusil_asalto, bala_fusil, recargar_fusil |
| 38 | 3: rifle_cerrojo, bala_rifle, recargar_rifle |
| 50 | 1: estación torreta_casera |

Niveles del 2 al 50 sin nada nuevo: 26, 28, 29, 31, 32, 33, 35, 36, 37, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49.

## Reglas de fabricación

Todo cumple.

## Avisos

Ninguno.
