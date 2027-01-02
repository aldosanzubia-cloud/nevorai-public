# V72 — Terreno y materiales del explorador

Este paso combina dos mejoras originales independientes sobre V71 R2
corregida: variación de amplia escala de la tierra y los detalles
textiles del explorador. Se conservan las fachadas/cubiertas V71 y sus
huellas de mallas importadas, el cielo original, la física y el juego.
Véanse V72_TERRENO_MACRO.md y V72_EXPLORADOR_MATERIALES.md para la
autoría, los recursos, las limitaciones y los costes por componente.

La ropa y mochila del explorador conservan el rig y todos los
triángulos desde cercano hasta cada LOD, ahora con atlas color,
normal y ORM. Se añaden sólo las copias necesarias de vértices de
cada carta UV: cuerpo 7,017 referenciados en near (+2,132), mochila
432 (sin aumento near). Total original 10,698 tris / 3 superficies.
Los personajes no-jugador y el GLB original se mantienen idénticos.
El suelo conserva todos los triángulos, canales anteriores y
colisiones; añade UV2 y tangentes. Ahorro deshabilita Detail del
suelo para reducir muestreo de shader, no la residencia de la textura.

Cuatro nuevos recursos ETC2 con mipmaps, importaciones: macro suelo
174,828 bytes; atlas color 349,596; normal 699,140; ORM 349,596.
Suma de contenedores 1,573,160 bytes (aprox. 1.50 MiB).
La suma de bytes codificados de las imágenes vivas excluyendo cabeceras
es 174,776 + 1,398,176 = 1,572,952. Las 14 texturas scan originales
retienen sus 4,019,808 bytes codificados, dimensiones y canales.
Ningún triángulo, malla de mundo, draw surface, colisión, luz ni
partícula nuevo; escena completa 77,898 tris / 320 superficies,
legado 64,926 / 280. La residencia de texturas y el número de vértices
procesados aumentan; el tiempo de fotograma debe comprobarse en
un Android real.

Pruebas combinadas de código fuente a 30/60 Hz de física (no FPS):
- Terreno: 8,371 comprobaciones por tasa, idénticos seis hashes de
  colisión y ocho canales anteriores de suelo/cráter, 15,844 triángulos
  físicos, y dos posiciones y direcciones de cámara por tasa exactamente
  iguales a V71 R2. Verifica UV2, tangentes, macro por perfil, humedad
  y material compartido por cráter.
- Explorador: 895,096 / 895,628 comprobaciones, ocho poses reales en
  movimiento por tasa, 0.0 m de delta de piel y de suela entre material
  original y nuevo; 21.398293 / 21.288301 m recorridos táctiles.
  La posición absoluta de la suela en el muestreo combinado a 60 Hz
  llegó 19.15 mm bajo el plano del actor tanto con la malla original
  como la nueva: no se atribuye a este cambio ni se promete eliminar
  la penetración preexistente. El archivo de partida y estado final
  tienen los mismos SHA que la ruta V71 (incluida transacción de Sair).

No se ha medido rasterizado, temperatura ni FPS en Android. Las
comparaciones técnicas muestran las mallas/poses/recursos reales con
proyección aproximada, no capturas del motor físico. La identidad
visual es de NÉVORAI, estilizada, aún no foto-realista/AAA. Se
mantienen todas las funciones y guardados.
