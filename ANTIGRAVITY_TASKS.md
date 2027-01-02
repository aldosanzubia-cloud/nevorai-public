# NÉVORAI — tarea vigente de Antigravity

Actualizado: 1 de enero de 2027, hora local de Chihuahua.
Repositorio: https://github.com/aldosanzubia-cloud/nevorai-public

## ACTIVA — AG-050-OPT: corregir la reutilización de caché junto a desniveles

- **Rama:** `antigravity/velo-gris-optimizacion-v68`.
- **PR:** [#56](https://github.com/aldosanzubia-cloud/nevorai-public/pull/56).
- **Revisión revisada:** `5d50a6c18464c1cd26cb9971c3de323f4f247d01`.
- **Estado:** corrección puntual requerida. No fusionar. Los tres problemas de la revisión anterior se resolvieron; conserva esas correcciones.

### Resultados de la revisión independiente

- 228,252 consultas densas del piso original: ninguna diferencia superior a 0.1 mm frente al algoritmo exacto; error máximo 0.000000834 m. Otras 146,900 consultas de coordenadas/transformaciones y 27,540 comprobaciones de celdas uniformes también pasaron.
- 420 pruebas de cambio OFF→ON del detalle: cero casos de caché obsoleta; situación de Kael anterior, separación real +1 mm tras reactivar.
- Victoria efectiva y las dos derrotas efectivas conservan los colores y emisiones originales. En las rutas táctiles reales a 30/60 Hz, la separación mínima observada de los vértices de apoyo fue +0.483/+0.551 mm, respectivamente.
- 10 secuencias originales: 9,975 comprobaciones aprobadas. Coste CPU del recorrido medido en escritorio headless, 3.067/2.783/3.017 ms antes frente a 1.033/0.950/0.967 ms para LOD0/1/2; mejora aproximada 66–68 %. No son mediciones de FPS de teléfono.

### Única corrección pendiente: caché de apoyo cerca de bordes

La revisión todavía reutiliza un soporte aproximado cuando el actor cruza una discontinuidad con un movimiento muy pequeño. En 960 casos de estrés de posición y pose, cinco diferencias cached/fresh superaron 4 mm. Reproducción exacta: Kael, LOD1, detalle ON, yaw π/2, z=8.9; pasar x=1.220 a x=1.2207 m (0.7 mm). El soporte antiguo es 0.00345547 m y el recalculado 0.01128463 m. El vértice realmente deformado en (1.13, 0.019171, 9.209902) atraviesa el pavimento de y=0.026 por **6.829 mm**; al forzar cálculo fresco queda separado +1 mm. El límite sigue siendo 4 mm.

- No reutilices aproximaciones de apoyo si la huella toca una celda no uniforme, mezcla niveles de piso o es incierta y cambia la transformación/pose del actor, por mínima que sea. Mantén la ruta rápida solo cuando la uniformidad y la equivalencia sean demostrables. Una solución conservadora con fallback exacto es preferible a tolerancias que ensanchen o ignoren bordes.
- Reproduce el caso exacto anterior, barrido de microdesplazamientos, cambios de pose/yaw y LOD0/1/2, detalle ON/OFF/ON. Audita los vértices realmente deformados contra el piso exacto; penetración máxima ≤4 mm. Conserva y repite la paridad densa, los tres resultados terminales y los recorridos originales a 30/60 Hz.
- La plaza actual es horizontal y fija. El límite superior de celda no es conservador si se inclina artificialmente la plaza: no amplíes el alcance a plazas inclinadas; documenta la precondición o usa fallback exacto para transformaciones inciertas.
- Vuelve a medir CPU con el mismo recorrido y calentamiento, sin afirmar FPS móvil. Preserva geometría, rieles físicos, señales 0.55/0.65 s, poderes, NPC, HUD, economía y guardado.

### Entrega

Actualiza **el mismo PR #56** con commits normales; no edites o fusiones PR #50 ni main. No instales dependencias ni publiques APK. No trabajes sobre nuevas ciudades, habitantes o fauna; el integrador lleva esos cambios por separado. Espera revisión independiente.

## Estado de colaboraciones

- AG-050-ARTE: PR #50 revisión `377a4ad`, integrada selectivamente y verificada en V68. Rendimiento móvil físico pendiente.
- AG-050-OPT: revisión anterior resuelta; únicamente afinación de caché en bordes pendiente. El integrador sigue con la estación de viajeros y fauna original.

Consulta siempre la tarea de `origin/main` antes de iniciar otro encargo.
