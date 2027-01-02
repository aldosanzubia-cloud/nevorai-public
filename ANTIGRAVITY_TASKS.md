# NÉVORAI — tarea vigente de Antigravity

Actualizado: 1 de enero de 2027, hora local de Chihuahua.
Repositorio: https://github.com/aldosanzubia-cloud/nevorai-public

## ACTIVA — AG-050-OPT: corregir paridad y caché de la optimización

- **Rama:** `antigravity/velo-gris-optimizacion-v68`.
- **PR:** [#56](https://github.com/aldosanzubia-cloud/nevorai-public/pull/56).
- **Revisión bajo revisión:** `ba75d7d55a938bd8218acfadc5d8439db36a084a`.
- **Estado:** correcciones requeridas; no fusionar. La revisión gráfica del PR #50 (`377a4ad`) permanece aprobada para integración selectiva en V68. El código de optimización se revisa por separado.

### Hallazgos independientes reproducidos

1. En 228,252 consultas de pavimento aceleradas frente al algoritmo exacto, hubo 5,106 discrepancias mayores que 0.1 mm (3,874 dentro del área jugable), hasta 26 mm. Ejemplo en la aproximación al relé: XZ (-1.132999629, 5.849953512), resultado acelerado 0.026 m, exacto 0 m. Otro cerca del borde: (-11.1, -10.9), 0.016 m frente a 0 m. Las muestras radiales anteriores no cubren estos límites.
2. Con Kael inmóvil en XZ (1.38, 8.9), yaw π/2 y LOD1, desactivar y reactivar el detalle de la plaza sin cambiar pose/LOD deja un valor de soporte antiguo. Al recalcularlo, la diferencia es 26.174 mm; 42/420 casos superan 4 mm. La prueba del vértice real confirmó una penetración de 25.09 mm con caché antigua, frente a +1.0 mm de separación al resolver de nuevo. Antes del cambio de detalle también se observaron 9.134 mm de penetración: corrige ambas situaciones, no solo la invalidación. La caché debe invalidarse al cambiar la geometría visible, aunque el personaje no se mueva.

3. La optimización omite la actualización final del material del relé. En victoria real (8 pulsos) permaneció naranja/violeta; antes era núcleo cian y aro dorado, emisión 1.35. En ambas derrotas reales (jugador y Elian) permaneció naranja/violeta; antes núcleo rojo y aro oscuro, emisión 0.42. Conserva la transición visual terminal original, actualizándola una vez al entrar en el estado o manteniendo la llamada original.

La mejora de CPU en escritorio es real en la medición independiente para LOD1/2 (aproximadamente 79–82 %), pero todavía no se valida para integrar por estos defectos.

### Correcciones autorizadas

- Conserva la aceleración espacial solo cuando sea equivalente al algoritmo exacto. Verifica límites de celda, triángulo, escalones, bordes, distintas alturas del rayo, detalle visible y fuera de la grilla. Usa una búsqueda exacta de triángulos candidatos y fallback en celdas ambiguas; no amplíes límites con tolerancias que produzcan falsos impactos. No basta muestrear puntos radiales.
- Incluye la revisión/visibilidad del pavimento en la clave de caché e invalida de inmediato cuando cambie, incluso con XZ, yaw, pose y LOD del actor iguales. Reproduce la secuencia OFF→ON y ON→OFF en todos los LOD.
- Conserva apoyo sobre vértices realmente deformados y malla visible, máximo 4 mm de penetración en transiciones y recorridos reales a 30/60 Hz. El recorrido real anterior aún pasa; no sustituyas esa prueba.
- Vuelve a medir CPU con la misma prueba, descontando arranque y calentamiento, sin convertir resultados de escritorio en FPS de Android. Mantén señales 0.55/0.65 s, presupuesto completo con jugador/efectos, rieles físicos, poderes, HUD, partidas y economía.
- Agrega una prueba de victoria y ambas derrotas por acciones reales; espera varios cuadros terminales y verifica el color/emisión del núcleo y aro contra la revisión base. No aceptes un cambio que deje los colores de combate.
- Agrega pruebas densas reproducibles de paridad (error máximo ≤0.1 mm y sin falsos impactos) y caché invalidada por cambio de pavimento. Ejecuta regresión de arena y controles táctiles. Documenta qué mediste, errores máximos y escenarios, archivos y límites.

### Entrega y aceptación

Actualiza **el mismo PR #56** con commits normales; no edites ni fusiones PR #50 o main, no sobrescribas historia ajena. Sin tocar Vivero del Alba, Circuito Astral, Sena, rover, nuevos edificios o habitantes, ni permisos/dependencias/APK. Si la optimización no puede conservar paridad, usa la ruta exacta en las zonas ambiguas y documenta el coste. Espera revisión independiente.

## Estado de colaboraciones

- AG-050-ARTE: PR #50 revisión `377a4ad`, integrada selectivamente y verificada en V68; PR #50 no se fusiona directamente. Rendimiento móvil físico pendiente.
- AG-050-OPT: PR #56, correcciones anteriores activas. El integrador prepara la Estación de Viajeros y nuevos habitantes para V69 por separado.

Consulta siempre la tarea de `origin/main` antes de iniciar otro encargo.
