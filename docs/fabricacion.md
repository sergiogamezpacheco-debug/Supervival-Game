# Fabricación

Camino: **materia prima → procesado → componente → herramienta/arma/ropa**. A mano solo se hace lo
justo para empezar; todo lo demás pide un banco del refugio (como en LDoE, pero con más bancos de por medio).
Pantalla: botón *Fabricar* (`scripts/ui/craft_screen.gd`): todas las recetas en tarjetas; las de banco dicen dónde se hacen.
Datos: `data/recipes.json` (`station` vacío = a mano) y `"tier"` en `data/items.json` (bruto / procesado / componente).

**Reglas** (las comprueba `python3 tools/simular_progresion.py`, sección «Reglas de fabricación» de `docs/balance.md`):
1. **Cadena por bancos**: cada objeto se fabrica en un solo banco (alternativas más baratas en el mismo banco; la
   recicladora y la hoguera son la excepción porque sacan lo mismo de otra materia). El banco **mejorado** de una cadena
   puede repetir lo del básico rindiendo más: aserradero > carpintería (tablones) y fundición > horno (acero).
   **Cadenas**: madera → tablón (carpintería o aserradero); pino → viga (aserradero); mineral → lingote (horno) → acero
   (fundición) → varilla y pieza mecánica (fundición) → hormigón armado, generador, torreta y armas de fuego.
2. **Tiempo según materiales**: ~5 s + 3 s por material (entre ¼ y 4 veces eso); procesar (horno, cocina, huerto…) va aparte.
3. **Costes por familia**: herramientas de piedra = madera + piedra; de hierro = mango + lingotes + cuerda; armas de fuego =
   acero + tornillos (+ placas y componentes las automáticas).
4. **Planos**: lo avanzado pide un plano aprendido (`"blueprint"` en la receta; objetos `type: blueprint` que se leen una vez
   y se guardan en `GS.blueprints`): armas de fuego automáticas, accesorios y munición especial. Salen en misiones y armeros militares.
5. **Reparar** cuesta el 40 % de los materiales de la receta según lo gastado (`GS.repair_cost`).


## A mano
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Cuerda | Fibra vegetal 3 | 1 |
| Hacha improvisada | Troncos 5, Piedra bruta 3 | 1 |
| Pico improvisado | Troncos 5, Piedra bruta 5 | 1 |
| Lanza de madera | Troncos 8, Fibra vegetal 2 | 1 |
| Antorcha | Troncos 2, Fibra vegetal 2 | 1 |
| Vendas simples | Tela 2 | 1 |

## Banco de carpintería
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Tablón | Troncos 2 | 3 |
| Tablón x2 | Troncos de pino 2 | 3 |
| Mango de herramienta | Troncos 2 | 3 |
| Trampa de pinchos | Tablón 4, Clavos 10, Cuerda 2 | 8 |

## Aserradero
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Viga reforzada | Troncos de pino 3, Clavos 4 | 10 |
| Tablón x4 | Troncos 3 | 10 |
| Tablón x3 | Troncos de pino 2 | 10 |

## Hoguera · arde con leña, carbón o combustible
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Carbón | Troncos 3 | 1 |
| Carne asada | Carne cruda 1 | 1 |
| Pescado asado | Pescado 1 | 1 |
| Lubina asada | Lubina 1 | 1 |
| Huevos fritos | Huevo 2 | 15 |

## Horno de fundición
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Carbón x2 | Troncos 2 | 6 |
| Lingote de hierro | Mena de hierro 3, Carbón 1 | 6 |
| Lingote de hierro | Mena de hierro 3, Troncos 3 | 6 |
| Lingote de hierro | Chatarra 4, Carbón 1 | 6 |
| Lingote de cobre | Mena de cobre 3, Carbón 1 | 14 |
| Acero forjado | Lingote de hierro 2, Carbón 2 | 12 |
| Plomo x2 | Chatarra 3 | 20 |
| Cemento x2 | Piedra bruta 4, Carbón 1 | 18 |

## Fundición
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Acero forjado x2 | Lingote de hierro 2, Carbón 1 | 18 |
| Varilla de hierro x4 | Acero forjado 1 | 18 |
| Pieza mecánica x2 | Acero forjado 1, Tornillos 4 | 18 |

## Banco de trabajo
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Clavos x6 | Chatarra 2 | 2 |
| Clavos x12 | Lingote de hierro 1 | 6 |
| Garrote con clavos | Mango de herramienta 1, Clavos 5 | 3 |
| Hacha de hierro (estación nv 2) | Mango de herramienta 1, Lingote de hierro 2, Cuerda 1 | 10 |
| Pico de hierro (estación nv 2) | Mango de herramienta 1, Lingote de hierro 3, Cuerda 1 | 10 |
| Componentes (estación nv 2) | Chatarra 4 | 18 |
| Placas de metal x2 | Lingote de hierro 1 | 8 |
| Tornillos x8 | Lingote de hierro 1 | 12 |
| Baúl de madera | Tablón 6, Clavos 4 | 4 |
| Cofre reforzado (estación nv 2) | Tablón 10, Lingote de hierro 6 | 10 |
| Estantería de madera | Tablón 8, Clavos 6 | 6 |
| Estantería industrial (estación nv 2) | Lingote de hierro 8, Placas de metal 4 | 15 |
| Estantería de taller (estación nv 2) | Tablón 6, Lingote de hierro 4 | 9 |
| Armario de madera | Tablón 12, Clavos 8, Cuerda 4 | 8 |
| Armario de metal (estación nv 2) | Lingote de hierro 15, Placas de metal 8, Tornillos 10 | 18 |
| Armario reforzado (estación nv 2) | Tablón 20, Lingote de hierro 12, Cuero curtido 6 | 20 |
| Caña de pescar | Troncos 2, Cuerda 3, Clavos 1 | 5 |
| Antorcha x2 | Troncos 2, Cera 1 | 19 |

## Banco de armas
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Machete | Acero forjado 2, Mango de herramienta 1, Cuero curtido 1 | 12 |
| Pólvora x2 | Carbón 2, Azufre 1 | 20 |
| Cuchillo de combate | Acero forjado 1, Cuero curtido 1 | 12 |
| Maza con pinchos | Lingote de hierro 3, Mango de herramienta 1, Clavos 8 | 13 |
| Lanza de acero | Acero forjado 2, Mango de herramienta 2, Cuerda 1 | 14 |
| Hacha de guerra | Acero forjado 3, Mango de herramienta 1, Cuero curtido 1 | 15 |
| Espada artesanal | Acero forjado 4, Cuero curtido 2 | 17 |
| Arco recurvo (estación nv 2) | Tablón 3, Cuerda 3, Cuero curtido 1 | 14 |
| Flecha x6 (estación nv 2) | Troncos 2, Fibra vegetal 2, Clavos 2 | 14 |
| Ballesta (estación nv 2) | Acero forjado 3, Tablón 3, Cuerda 2, Tornillos 6 | 18 |
| Virote x5 (estación nv 2) | Troncos 2, Clavos 3 | 18 |
| Arco compuesto (estación nv 2) | Acero forjado 2, Tablón 2, Cuerda 4, Tornillos 4 | 20 |
| Pistola 9 mm (estación nv 3) | Acero forjado 3, Placas de metal 2, Tornillos 6, Pieza mecánica 1 | 22 |
| Balas 9 mm x10 (estación nv 3) | Lingote de cobre 1, Plomo 1, Pólvora 2 | 22 |
| Balas 9 mm x10 (estación nv 3) | Casquillos de 9 mm 10, Plomo 1, Pólvora 2 | 22 |
| Revólver (estación nv 3) | Acero forjado 4, Tablón 1, Tornillos 6, Pieza mecánica 1 | 24 |
| Escopeta recortada (estación nv 3) | Acero forjado 3, Tablón 2, Tornillos 4, Pieza mecánica 1 | 25 |
| Cartuchos de escopeta x6 (estación nv 3) | Lingote de cobre 1, Plomo 2, Pólvora 2 | 25 |
| Cartuchos de escopeta x6 (estación nv 3) | Cartuchos vacíos 6, Plomo 2, Pólvora 2 | 25 |
| Escopeta de corredera (estación nv 3) | Acero forjado 4, Tablón 2, Tornillos 8, Placas de metal 2, Pieza mecánica 2 | 27 |
| Subfusil (estación nv 3) | Acero forjado 5, Placas de metal 4, Tornillos 10, Componentes 2, Pieza mecánica 2 | 30 |
| Fusil de asalto (estación nv 3) | Acero forjado 6, Placas de metal 5, Tornillos 12, Componentes 3, Pieza mecánica 3 | 34 |
| Balas de fusil x10 (estación nv 3) | Lingote de cobre 2, Plomo 1, Pólvora 3 | 34 |
| Balas de fusil x10 (estación nv 3) | Casquillos de fusil 10, Plomo 1, Pólvora 3 | 34 |
| Rifle de cerrojo (estación nv 3) | Acero forjado 6, Tablón 3, Tornillos 8, Tarro de cristal 1, Pieza mecánica 2 | 38 |
| Balas de rifle x5 (estación nv 3) | Lingote de cobre 1, Plomo 1, Pólvora 3 | 38 |
| Balas de rifle x5 (estación nv 3) | Casquillos de fusil 5, Plomo 1, Pólvora 3 | 38 |
| Flecha x10 (estación nv 2) | Troncos 2, Pluma 4, Clavos 2 | 15 |
| Silenciador (estación nv 3) | Acero forjado 2, Tornillos 4, Tela resistente 1 | 22 |
| Mira telescópica (estación nv 3) | Acero forjado 1, Tarro de cristal 1, Tornillos 3, Componentes 1 | 22 |
| Cargador ampliado (estación nv 3) | Acero forjado 2, Placas de metal 1, Tornillos 3 | 22 |
| Cartucho incendiario x6 (estación nv 3) | Cartuchos vacíos 6, Pólvora 2, Combustible 1 | 22 |
| Bala perforante x10 (estación nv 3) | Casquillos de fusil 10, Pólvora 3, Acero forjado 1 | 22 |

## Mesa de costura
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Tela resistente | Tela 2, Fibra vegetal 2 | 4 |
| Cuero curtido | Piel 2, Fibra vegetal 1 | 10 |
| Camiseta | Tela resistente 2 | 4 |
| Pantalón de tela | Tela resistente 3, Cuerda 2 | 4 |
| Gorra | Tela resistente 1, Fibra vegetal 3 | 4 |
| Guantes de trabajo | Piel 1, Tela resistente 1, Cuerda 1 | 4 |
| Mochila de lona | Tela resistente 3, Cuerda 3, Piel 3 | 5 |
| Chaqueta de piel (estación nv 2) | Cuero curtido 3, Tela resistente 2, Cuerda 1 | 10 |
| Pantalón cargo (estación nv 2) | Tela resistente 4, Cuerda 2, Cuero curtido 1 | 12 |
| Botas de piel (estación nv 2) | Cuero curtido 2, Cuerda 2, Tablón 1 | 12 |
| Chaleco táctico (estación nv 2) | Tela resistente 3, Acero forjado 2, Cuerda 3 | 18 |
| Mochila de excursión (estación nv 2) | Mochila de lona 1, Cuero curtido 3, Tela resistente 4, Cuerda 4 | 16 |
| Mochila táctica (estación nv 3) | Mochila de excursión 1, Tela resistente 6, Cuero curtido 4, Acero forjado 2, Componentes 2 | 25 |
| Traje de buzo (estación nv 2) | Tela resistente 4, Cuero curtido 4, Cuerda 2 | 12 |
| Traje NBQ (estación nv 2) | Tela resistente 5, Cuero curtido 3, Plomo 3, Cuerda 2 | 22 |
| Máscara de gas | Cuero curtido 2, Carbón 3, Tarro de cristal 1, Cuerda 1 | 21 |
| Tela resistente | Tela 2, Cera 2 | 19 |
| Abrigo de invierno | Piel 6, Tela 4, Cuero curtido 2 | 10 |
| Gorro de lana | Tela 3, Fibra vegetal 4 | 5 |
| Sombrero de paja | Fibra vegetal 10 | 4 |

## Mesa de cantería
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Bloque de piedra | Piedra bruta 3 | 5 |

## Secadero de alimentos
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Carne seca | Carne cruda 2 | 7 |

## Huerto
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Seta x4 | Seta 1 | 14 |
| Fibra vegetal x8 | Fibra vegetal 2 | 14 |
| Seta x8 | Seta 1, Compost fértil 1 | 14 |
| Hortalizas x6 | Abono orgánico 1, Fibra vegetal 2 | 14 |

## Compostadora
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Compost fértil x2 | Comida podrida 3, Fibra vegetal 2 | 13 |
| Abono orgánico x2 | Comida podrida 5, Tierra 2 | 13 |
| Humus rápido | Comida podrida 4, Agua sucia 1 | 13 |
| Compost fértil | Fibra vegetal 10 | 13 |
| Compost fértil | Carne cruda 3 | 13 |
| Tierra x3 | Piedra bruta 2, Compost fértil 1 | 13 |

## Mesa médica
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Vendas simples x2 | Tela 2, Fibra vegetal 1 | 16 |
| Botiquín | Vendas simples 2, Seta 2, Tela 1 | 16 |
| Antídoto | Seta 2, Bayas 2, Azufre 1 | 16 |

## Recicladora · necesita el generador
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Componentes | Chatarra 10 | 22 |
| Lingote de hierro | Chatarra 20 | 22 |
| Lingote de aluminio | Chatarra 30 | 22 |
| Lingote de cobre | Chatarra 40 | 22 |

## Cocina de campo · arde con leña, carbón o combustible
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Plato cocinado | Carne cruda 2, Seta 1 | 9 |
| Guiso de setas | Seta 4, Agua sucia 1 | 9 |
| Conserva de carne | Carne cruda 3, Lata vacía 1, Sal 1 | 9 |
| Conserva de bayas | Bayas 5, Lata vacía 1, Sal 1 | 9 |
| Sal | Agua sucia 2 | 9 |
| Tarro esterilizado | Tarro de cristal 1, Agua sucia 1 | 9 |
| Conserva de carne | Carne cruda 3, Tarro esterilizado 1 | 9 |
| Conserva de bayas | Bayas 5, Tarro esterilizado 1 | 9 |
| Agua hervida | Agua sucia 1 | 9 |
| Cantimplora vacía | Lingote de hierro 1, Cuero curtido 1, Cuerda 1 | 9 |
| Cantimplora | Cantimplora vacía 1, Agua sucia 2 | 9 |

## Destilería · arde con leña, carbón o combustible
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Agua purificada | Agua sucia 2 | 11 |
| Alcohol | Bayas 6, Agua purificada 1 | 11 |
| Combustible (estación nv 2) | Alcohol 2, Carbón 2 | 13 |

## Banco de electrónica · necesita el generador
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Cable de cobre x4 | Lingote de cobre 1 | 23 |
| Circuito básico | Componentes 2, Cable de cobre 2 | 23 |
| Circuito avanzado | Circuito básico 2, Cable de cobre 3, Lingote de cobre 1 | 23 |
| Batería | Lingote de cobre 1, Ácido 1, Componentes 1 | 23 |
| Contador Geiger | Circuito básico 2, Batería 1, Placas de metal 1, Cable de cobre 3 | 23 |

## Mesa química · necesita el generador
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Vendas avanzadas x2 | Tela resistente 1, Alcohol 1 | 21 |
| Adrenalina | Agua purificada 1, Bayas 3, Azufre 1 | 21 |
| Cóctel molotov | Botella vacía 1, Combustible 1, Tela 1 | 21 |
| Ácido | Azufre 2, Agua purificada 1 | 21 |
| Pastillas de yodo x2 | Sal 2, Ácido 1 | 21 |

## Mercader
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Moneda de La Atalaya x2 | Troncos 20 | 1 |
| Moneda de La Atalaya x3 | Tablón 10 | 1 |
| Moneda de La Atalaya x2 | Carne cruda 5 | 1 |
| Moneda de La Atalaya x2 | Piel 3 | 1 |
| Moneda de La Atalaya x2 | Tela 10 | 1 |
| Moneda de La Atalaya x2 | Hortalizas 6 | 1 |
| Moneda de La Atalaya x2 | Carbón 10 | 1 |
| Conserva de carne | Moneda de La Atalaya 4 | 1 |
| Agua purificada x2 | Moneda de La Atalaya 3 | 1 |
| Vendas simples x3 | Moneda de La Atalaya 3 | 1 |
| Cuerda x5 | Moneda de La Atalaya 2 | 1 |
| Sal x5 | Moneda de La Atalaya 2 | 1 |
| Botiquín | Moneda de La Atalaya 10 | 1 |
| Mochila de excursión | Moneda de La Atalaya 25 | 1 |
| Traje de buzo | Moneda de La Atalaya 18 | 1 |
| Gallina | Moneda de La Atalaya 4 | 1 |
| Enjambre | Moneda de La Atalaya 10 | 1 |
| Moneda de La Atalaya x2 | Miel 2 | 1 |
| Moneda de La Atalaya | Huevo 4 | 1 |
| Semillas de bayas x3 | Moneda de La Atalaya 1 | 1 |
| Semillas de cebolla x3 | Moneda de La Atalaya 1 | 1 |
| Semillas de zanahoria x3 | Moneda de La Atalaya 2 | 1 |
| Semillas de tomate x3 | Moneda de La Atalaya 3 | 1 |

## Armero
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Moneda de La Atalaya x2 | Lingote de hierro 3 | 1 |
| Moneda de La Atalaya x2 | Acero forjado 1 | 1 |
| Moneda de La Atalaya x2 | Componentes 3 | 1 |
| Moneda de La Atalaya x3 | Pólvora 5 | 1 |
| Lanza de madera | Moneda de La Atalaya 3 | 1 |
| Garrote con clavos | Moneda de La Atalaya 6 | 1 |
| Casco de obra | Moneda de La Atalaya 8 | 1 |
| Trampa de pinchos | Moneda de La Atalaya 5 | 1 |
| Machete | Moneda de La Atalaya 12 | 1 |
| Botas de piel | Moneda de La Atalaya 10 | 1 |
| Cóctel molotov x2 | Moneda de La Atalaya 6 | 1 |
| Chaleco táctico | Moneda de La Atalaya 20 | 1 |
| Hacha de hierro | Moneda de La Atalaya 15 | 1 |
| Pico de hierro | Moneda de La Atalaya 15 | 1 |
| Virote x6 | Moneda de La Atalaya 4 | 1 |
| Arco recurvo | Moneda de La Atalaya 25 | 1 |
| Flecha x6 | Moneda de La Atalaya 3 | 1 |
| Ballesta | Moneda de La Atalaya 40 | 1 |

## Armería de Villamuralla
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Ficha de Villamuralla x3 | Componentes 2 | 1 |
| Ficha de Villamuralla x2 | Pólvora 4 | 1 |
| Ficha de Villamuralla | Casquillos de fusil 10 | 1 |
| Ficha de Villamuralla x3 | Acero forjado 1 | 1 |
| Balas 9 mm x10 | Ficha de Villamuralla 4 | 1 |
| Cartuchos de escopeta x6 | Ficha de Villamuralla 5 | 1 |
| Balas de fusil x10 | Ficha de Villamuralla 7 | 1 |
| Balas de rifle x6 | Ficha de Villamuralla 8 | 1 |
| Pistola 9 mm | Ficha de Villamuralla 25 | 1 |
| Escopeta de corredera | Ficha de Villamuralla 45 | 1 |
| Subfusil | Ficha de Villamuralla 70 | 1 |
| Rifle de cerrojo | Ficha de Villamuralla 90 | 1 |
| Fusil de asalto | Ficha de Villamuralla 140 | 1 |
| Chaleco táctico | Ficha de Villamuralla 18 | 1 |

## Botica
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Ficha de Villamuralla x2 | Hortalizas 5 | 1 |
| Ficha de Villamuralla x2 | Carne seca 3 | 1 |
| Ficha de Villamuralla | Agua purificada 2 | 1 |
| Ficha de Villamuralla x2 | Plato cocinado 1 | 1 |
| Vendas simples x3 | Ficha de Villamuralla 2 | 1 |
| Vendas avanzadas | Ficha de Villamuralla 4 | 1 |
| Antídoto | Ficha de Villamuralla 5 | 1 |
| Botiquín | Ficha de Villamuralla 9 | 1 |
| Adrenalina | Ficha de Villamuralla 12 | 1 |
| Conserva de carne x2 | Ficha de Villamuralla 4 | 1 |
| Agua purificada x2 | Ficha de Villamuralla 2 | 1 |
| Semillas de bayas x3 | Ficha de Villamuralla 1 | 1 |
| Semillas de cebolla x3 | Ficha de Villamuralla 1 | 1 |
| Semillas de zanahoria x3 | Ficha de Villamuralla 2 | 1 |
| Semillas de tomate x3 | Ficha de Villamuralla 3 | 1 |

## Caravana de Ruperto
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Rifle de cerrojo | Moneda de La Atalaya 60 | 1 |
| Rifle de cerrojo | Ficha de Villamuralla 70 | 1 |
| Arco compuesto | Moneda de La Atalaya 45 | 1 |
| Arco compuesto | Ficha de Villamuralla 50 | 1 |
| Mochila táctica | Moneda de La Atalaya 30 | 1 |
| Mochila táctica | Ficha de Villamuralla 35 | 1 |
| Chaleco táctico | Moneda de La Atalaya 18 | 1 |
| Chaleco táctico | Ficha de Villamuralla 16 | 1 |
| Adrenalina x2 | Moneda de La Atalaya 18 | 1 |
| Adrenalina x2 | Ficha de Villamuralla 20 | 1 |
| Circuito avanzado x2 | Moneda de La Atalaya 16 | 1 |
| Circuito avanzado x2 | Ficha de Villamuralla 18 | 1 |
| Batería x2 | Moneda de La Atalaya 10 | 1 |
| Batería x2 | Ficha de Villamuralla 12 | 1 |
| Tarjeta verde | Moneda de La Atalaya 25 | 1 |
| Tarjeta verde | Ficha de Villamuralla 25 | 1 |
| Balas de rifle x8 | Moneda de La Atalaya 8 | 1 |
| Balas de rifle x8 | Ficha de Villamuralla 9 | 1 |
| Traje de buzo | Moneda de La Atalaya 35 | 1 |
| Traje de buzo | Ficha de Villamuralla 40 | 1 |
| Botiquín x2 | Moneda de La Atalaya 12 | 1 |
| Botiquín x2 | Ficha de Villamuralla 14 | 1 |
| Pólvora x10 | Moneda de La Atalaya 6 | 1 |
| Pólvora x10 | Ficha de Villamuralla 7 | 1 |
| Ficha de Villamuralla x3 | Moneda de La Atalaya 4 | 1 |
| Moneda de La Atalaya x3 | Ficha de Villamuralla 4 | 1 |
| Moneda de La Atalaya x2 | Piel 5 | 1 |
| Ficha de Villamuralla x2 | Chatarra 15 | 1 |

## Puesto de la verbena (La Atalaya)
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Arco compuesto | Moneda de La Atalaya 30 | 1 |
| Espada artesanal | Moneda de La Atalaya 35 | 1 |
| Mochila táctica | Moneda de La Atalaya 40 | 1 |
| Abrigo de invierno | Moneda de La Atalaya 18 | 1 |
| Miel | Moneda de La Atalaya 3 | 1 |
| Plano de accesorios | Moneda de La Atalaya 60 | 1 |
| Sombrero de paja | Moneda de La Atalaya 5 | 1 |

## Puesto de la verbena (Villamuralla)
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Rifle de cerrojo | Ficha de Villamuralla 60 | 1 |
| Mira telescópica | Ficha de Villamuralla 35 | 1 |
| Cargador ampliado | Ficha de Villamuralla 40 | 1 |
| Plano de munición especial | Ficha de Villamuralla 70 | 1 |
| Traje NBQ | Ficha de Villamuralla 45 | 1 |
| Vendas avanzadas | Ficha de Villamuralla 6 | 1 |
| Adrenalina | Ficha de Villamuralla 10 | 1 |

## Mercader del muelle
| Resultado | Ingredientes | Nivel |
|---|---|---|
| Plancha de casco x2 | Pescado 6, Moneda de La Atalaya 4 | 1 |
| Hélice de barco | Lubina 3, Moneda de La Atalaya 15 | 1 |
| Brújula náutica | Lubina 2, Moneda de La Atalaya 12 | 1 |
| Plancha de casco x2 | Pescado 6, Ficha de Villamuralla 5 | 1 |
| Moneda de La Atalaya x3 | Pescado 5 | 1 |
| Moneda de La Atalaya x4 | Lubina 1 | 1 |
| Caña de pescar | Moneda de La Atalaya 8 | 1 |

## Mecánicas
- **Fuego propio** (cocina de campo y destilería): pestaña *Fuego* para echar troncos (1 min), carbón (3 min) o
  combustible (10 min); lo que fabricas gasta el fuego que dura. La barra *Energía* (llama) es ese fuego (máx. 30 min).
- **Generador** (mesa química, banco de electrónica, recicladora): barra *Energía* con la batería. El combustible le da 20 min.
- **Agua**: el recolector llena botellas vacías (10 de agua cada una) → *agua sucia* (sed +15, vida −4). Se hierve en la
  cocina (agua hervida, +30) o se destila (agua purificada, +45, base de medicinas). Las botellas, la cantimplora y el
  agua dejan el envase vacío al beber.
- **Cantimplora**: se hace vacía en la cocina y se llena con 2 de agua sucia (que hierve); da +60 y vuelve vacía.
- **Cóctel molotov**: se equipa como arma; el botón dice *Lanzar* y apunta al enemigo más cercano a menos de 11 m.
  Deja un charco de fuego de 2,6 m que quema 14 por segundo durante 5 s (a ti no te quema).
- **Trampa de pinchos**: desde el inventario, *Colocar* (delante de ti). Hace 40 a lo que la pise (una vez por criatura
  cada 1,2 s) y aguanta 4 golpes; con enemigos lejos se puede *Recoger* con los golpes que le queden. Se guarda por zona.
- **Comida que caduca** (tiempo real, también con el juego cerrado y dentro de los cofres): carne cruda 48 h,
  carne asada 72 h, plato cocinado y guiso 5 días, bayas y setas 5 días, carne seca 7 días. Al juntar un montón se queda la
  fecha de la más vieja; caducada se vuelve *comida podrida* (vida −10). En el inventario pone cuánto le queda.
- **Conservas (no caducan)**: en la cocina, lata vacía + **sal** (sale de hervir 2 de agua sucia) o un **tarro de
  cristal esterilizado** (tarro + agua sucia hervidos). Latas y tarros salen en cofres, taquillas y cajas.
- **Compostadora** (nivel 13, sin energía): *Compost* — compost fértil (3 de comida podrida + 2 de fibra → 2),
  abono orgánico (5 de podrida + 2 de tierra → 2), humus rápido (4 de podrida + 1 de agua sucia); *Residuos* — compost
  con 10 de fibra o 3 de carne cruda; *Suelo* — tierra (2 de piedra + 1 de compost → 3). En el huerto: con compost
  las bayas dan 12 en 7 min (sin nada 6 en 10) y las setas 8 en 10 min; con humus, 8 bayas en 3 min; las
  **hortalizas** (patatas y zanahorias) solo crecen con abono orgánico (1 + 2 de fibra → 6).
- **Recolectar con herramienta**: pinos solo con hacha; rocas y vetas solo con pico. A mano: ramas secas (madera),
  piedras sueltas (piedra), hierba, arbustos, setas y restos metálicos. El botón muestra la herramienta que toca
  (en gris si no la llevas).
- **Pendiente**: pestaña *Dispositivos* del banco de electrónica (linterna táctica, alarma de movimiento, torreta),
  que usarán los circuitos y baterías.
