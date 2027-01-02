# V72 — Variación original de terreno

Se conserva la forma y recorribilidad anterior de Aurora. El suelo tenía
una mezcla de pasto, tierra y piedra de alta frecuencia repetida cada
2.7 m. Esta capa original de amplia escala añade variación cálida,
musgo/vegetación, tierra seca y bordes discretos de los senderos reales.
No se reemplaza la microtextura existente, ni el ORM, los colores de
vértice, posiciones, rutas, colisiones, sombras o materiales del resto
del mundo. El meteorito mantiene los mismos 432 vértices de cráter,
huella física y guardados originales.

El recurso assets/terrain/aurora-earth-macro-v72.png es una imagen
512×512, 178,851 bytes de origen, proyectada sobre 128×96 m del mundo
mediante UV2 continuo. El detalle usa el StandardMaterial3D incorporado,
mezcla MUL; no introduce geometría, malla, lote, colisión, shader propio
ni per-frame update. Se añade a los 1,233 vértices del suelo y cráter
la UV2 afín y tangentes finitas; se preservan los exactos canales
posiciones/normales/colores/UV1 y seis chunks físicos con 15,844 tris.
Equilibrado y Alto muestran la capa; Ahorro deshabilita Detail, aunque
el recurso de textura sigue residente. El coste lógico del shader
incorporado puede añadir tres muestras (albedo, normal y máscara
constantes por defecto), no se afirma sólo una muestra ni FPS.
Importación ETC2 con mips: 174,828 bytes esperados.

Proveniencia: creación original sin imágenes adquiridas ni servicios
externos. El generador fuente exacto
asset-source/create_terrain_macro_v72.py usa NumPy/Pillow únicamente
en desarrollo. Para reproducir en aislamiento, copiar el script en
un directorio de trabajo y crear repo/native/aurora-pilot/assets/terrain
en ese directorio antes de ejecutarlo, nunca sobre el archivo aprobado.
SHA-256 de la imagen original:
43c13f200963bf7a7f439f61e47f8663edfda8a923eb4417f6fc3ac482f76556.

tests/terrain_macro_v72_smoke.gd verifica los hashes de todos los
canales anteriores y seis formas de colisión, detalle por perfil y
clima, continuidad macro del cráter y poses reales de cámara. La
comparación técnica de terreno no es una captura Android ni prueba
de PBR completo o FPS. El objetivo es mejorar materialidad sin retocar
el mapa. Se necesita comparar un recorrido idéntico en el teléfono
para comprobar apariencia, tiempo de fotograma, temperatura y coste
del perfil gráfico.
