# V50 — Remate del Alba en la Comisaría de Aurora

La arquitectura cívica de Aurora adopta un lenguaje original: dos cuerpos
ascendentes de metal facetado enmarcan un núcleo azul verdoso. El remate
tiene espesor real y se asienta en una pieza continua sobre el parapeto
de la cubierta del atrio. En primer plano aparecen una segunda faceta
elevada en cada ala y dos pequeñas fijaciones/incrustaciones; de lejos
se mantiene la silueta esencial. No es un logotipo real ni una copia de
arquitectura de otro juego.

Se sitúa sobre la cubierta existente, local X=-3,39..1,79 m,
Y=4,38..5,54 m y Z=4,00..4,70 m; la base se solapa con el parapeto
original (altura máxima 4,52 m), sin tocar la marquesina y su señalética.
Las piezas auxiliares quedan asentadas en el remate, fuera del espacio
alcanzable por el jugador. El núcleo utiliza el mismo material sin
sombreado del resto de la señalética, una tonalidad verdosa desaturada
y tamaño pequeño; no se añade ninguna fuente de iluminación.

Presupuesto: 196 triángulos cercanos / 80 lejanos nuevos (160/68 metal y
36/12 acento). Se añaden a los dos lotes de detalle ya existentes, cero
superficies o materiales adicionales. Totales de la comisaría 3.354/2.578
triángulos con 9 superficies, 98 formas físicas y 5 letreros idénticos.
No se altera el interior, el motor visual, el acceso adaptado al terreno,
la ruta de Iria Ríos, el circuito del rover ni el guardado.

Pruebas: police_alba_crown_smoke.gd comprueba 1.133 aserciones de geometría,
normales, memoria de mallas, límites, profundidad y visibilidad del nuevo
remate, con las cuatro matrices de detalle previamente existentes
verificadas byte por byte antes de los nuevos vértices. Las pruebas
históricas de demostración, ciudad, agente, materiales y rover conservan
sus recorridos y comprobaciones físicas (solo se actualizan los conteos
geométricos esperados). Sin nuevas texturas ni dependencias. La comparación
técnica visual de mallas no es una captura raster del teléfono; no se
presenta como medición de FPS, batería o temperatura del Android físico.
