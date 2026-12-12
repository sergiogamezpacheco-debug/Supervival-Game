# Balance y progresión (simulación)

Generado con `python3 tools/simular_progresion.py` a partir de `data/*.json`. Jugador medio en sesiones de 30 min:
recoge, fabrica, construye, mata algún infectado, descubre una zona por sesión y hace una misión cada dos.

## Tiempo hasta cada nivel

| Nivel | XP del paso | Minutos jugados | Sesiones |
|---|---|---|---|
| 2 | 30 | 1 | 0.0 |
| 5 | 135 | 10 | 0.3 |
| 10 | 585 | 64 | 2.1 |
| 15 | 1640 | 222 | 7.4 |
| 20 | 2525 | 503 | 16.8 |
| 25 | 4655 | 967 | 32.2 |
| 30 | 5685 | 1602 | 53.4 |
| 40 | 9985 | 3512 | 117.1 |
| 50 | 15365 | 6344 | 211.5 |
| 60 | 21795 | 10170 | 339.0 |
| 80 | 37690 | 20989 | 699.6 |

## Desbloqueos por nivel

| Nivel | Novedades |
|---|---|
| 1 | 26: cuerda, hacha_piedra, pico_piedra, lanza, antorcha, venda, carbon_hoguera, carne_asada … |
| 2 | 2: clavos, estación cofre |
| 3 | 5: tablon, tablon_pino, mango, garrote, estación carpinteria |
| 4 | 8: tela_resistente, camiseta, pantalon_tela, gorra, guantes, baul_madera, sombrero_paja, estación mesa_costura |
| 5 | 5: mochila, bloque_piedra, cana_pescar, gorro_lana, estación cantero |
| 6 | 7: carbon_horno, lingote_carbon, lingote_hierro, lingote_chatarra, clavos_hierro, estanteria_madera, estación horno |
| 7 | 2: carne_seca, estación secadero |
| 8 | 5: viga, trampa_pinchos, placa_metal, armario_madera, estación gimnasio |
| 9 | 14: plato_cocinado, guiso_setas, conserva_carne, conserva_bayas, sal, tarro_esterilizado, conserva_carne_tarro, conserva_bayas_tarro … |
| 10 | 7: hacha_hierro, pico_hierro, cuero, chaqueta_piel, cofre_reforzado, abrigo_invierno, estación puesto_vigia |
| 11 | 4: agua_purificada, alcohol, carbon_destileria, estación destileria |
| 12 | 9: acero, machete, pantalon_cargo, botas, tornillos, traje_buzo, cuchillo_combate, estación banco_armas … |
| 13 | 9: compost, abono_organico, humus, compost_fibra, compost_carne, tierra, combustible, maza_pinchos … |
| 14 | 12: lingote_cobre, cultivo_bayas, cultivo_setas, cultivo_fibra, cultivo_bayas_abono, cultivo_setas_abono, cultivo_hortalizas, cultivo_bayas_humus … |
| 15 | 5: estanteria_industrial, hacha_guerra, huevos_fritos, flecha_plumas, estación gallinero |
| 16 | 5: mochila_excursion, venda_medica, botiquin, antidoto, estación mesa_medica |
| 17 | 1: espada |
| 18 | 7: componentes, chaleco, armario_metal, ballesta, virote, cemento, varilla_hierro |
| 19 | 3: antorcha_cera, tela_encerada, estación colmena |
| 20 | 5: polvora, armario_reforzado, arco_compuesto, plomo, estación generador |
| 21 | 8: vendas_avanzadas, antidoto_quimica, estimulante, molotov, acido, mascara_gas, pastillas_yodo, estación mesa_quimica |
| 22 | 8: reciclar_componentes, reciclar_hierro, reciclar_cobre, pistola, bala_9mm, recargar_9mm, traje_nbq, estación recicladora |
| 23 | 6: cable_cobre, circuito, circuito_avanzado, bateria, contador_geiger, estación banco_electronica |
| 24 | 2: revolver, silenciador |
| 25 | 4: mochila_tactica, escopeta_recortada, cartucho, recargar_cartucho |
| 27 | 2: escopeta, cartucho_incendiario |
| 29 | 1: mira |
| 30 | 1: subfusil |
| 31 | 1: cargador_ampliado |
| 34 | 4: fusil_asalto, bala_fusil, recargar_fusil, bala_perforante |
| 38 | 3: rifle_cerrojo, bala_rifle, recargar_rifle |
| 50 | 1: estación torreta_casera |

Niveles del 2 al 50 sin nada nuevo: 26, 28, 32, 33, 35, 36, 37, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49.

## Avisos

Ninguno.
