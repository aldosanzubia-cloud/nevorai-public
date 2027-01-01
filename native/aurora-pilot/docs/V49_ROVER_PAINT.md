# V49 — Pintura del rover civil con detalle PBR

La carrocería conserva exactamente la forma original, número de triángulos
(1.678 cerca / 734 lejos, ruedas incluidas), cinco superficies, colores de
vértice, normales geométricas, colisión y conducción. Se añaden UV proyectadas
por cada cara y tangentes ortogonales; las ruedas permanecen sin cambios.

Un mismo material comparte tres atlas comprimidos de 512×512 (color,
normal OpenGL Y+ y rugosidad). Solo las caras originales de pintura verde
y techo usan el parche derivado del material externo. Vidrio, lámparas,
guardabarros oscuros y otros detalles usan un parche neutro separado para
preservar su color y rugosidad. No hay geometría, superficie, luz ni sombra
nueva. El detalle normal modifica el sombreado, no el contorno ni la física.
La textura de rugosidad se multiplica por el valor original .49. Tras revisar la primera comparación técnica, se redujo la variación de color al 45% respecto al blanco, la fuerza de normales a .28 y la variación de rugosidad al 70%. Así se evita una apariencia de piedra o mármol en un vehículo pintado.

La fuente es Painted Metal 005 de ambientCG, CC0 1.0 Universal, elegida en
lugar de la variante 006 con óxido marcado. Se descarga únicamente el ZIP
oficial 1K JPG; se verifican el archivo y los tres mapas, sin ejecutar ni
incorporar los archivos de escena incluidos. Aunque el catálogo lo etiqueta
como verde, el JPEG de color es rojizo; se utiliza su luminancia normalizada
para conservar el verde propio de Aurora. Los tres atlas comprimidos con
mipmaps suman 699.104 bytes de datos codificados en las pruebas headless.
Los archivos PNG fuente suman 351.418 bytes. La receta reproducible de
transformación sin red está en asset-source/prepare_rover_material.py y los
enlaces/hashes se registran en docs/provenance/ambientcg-rover-v49.json.

La prueba rover_material_smoke.gd valida UV, tangentes, material compartido,
presupuestos, compresión y mipmaps. Las pruebas nativas de conducción y los
14 mapas anteriores se mantienen. La textura añade microdetalle real
derivado de un material CC0; no se afirma calidad fotorrealista AAA ni
rendimiento en un teléfono físico sin medirlo. Comparación visual técnica
de geometría y material, no captura raster Android.
