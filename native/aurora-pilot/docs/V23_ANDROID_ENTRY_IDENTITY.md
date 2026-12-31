# Aurora V23 — Accesos del mercado y la clínica

Refinamiento gráfico incremental y original. El mercado de Lúmina incorpora relieves de bronce, una placa con madera existente y su rótulo. La clínica conserva su cruz y rótulo y añade molduras turquesa y placas laterales. Las puertas siguen abiertas y transitables; no se añaden volúmenes de colisión, luces, mapas de textura ni nuevas dependencias.

- Mercado: 50 triángulos nuevos en dos superficies opacas; clínica: 60 triángulos nuevos en una superficie opaca. En total, +110 triángulos y +3 superficies, sin nuevas sombras proyectadas. Referencia de escena seleccionada: 47,878 a 47,988 triángulos (+0.23%). No es una estimación de FPS.
- Las comprobaciones independientes sobre la fuente privada equivalente y los recursos exactos del APK de desarrollo dieron 27/27 pruebas cada una. Compararon 18 perfiles con 98/108 colliders históricos intactos, 99 rayos de montaje, 1,393 comprobaciones geométricas y 37 guardados sintéticos históricos byte a byte. No se alteraron las funciones ni el estado persistente.
- Godot 4.8, Compatibility, Android ARM64; el preset de esta copia permanece sin firma. No se ha medido rendimiento, captura rasterizada, temperatura ni legibilidad en un teléfono Android real.

El siguiente trabajo visual debe priorizar una mejora que se note al recorrer Aurora, sin añadir coste desproporcionado. Las aportaciones de movimiento en ramas `antigravity/` se revisarán por separado y luego junto con los accesos existentes.
