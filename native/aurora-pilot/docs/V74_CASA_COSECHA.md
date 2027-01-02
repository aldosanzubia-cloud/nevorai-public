# V74 — Casa de cosecha, Aurora

## Propósito y sitio
Pabellón agrícola original del sector sudeste de Aurora: dos camas de cultivo de hojas/frutos ficticios, mostrador de muestras, rampa y cubierta real. Arelia (horticultora) y Solan (conservador de alimentos) son dos habitantes adultos nuevos: caminan puestos distintos, revisan cultivos/muestras y ofrecen información en diálogo nativo. Se resguardan de la lluvia bajo la cubierta. No hay compra, inventario, cosecha automática, recompensas, nuevos servicios fingidos ni mutaciones a los guardados.

Parcela R1 evaluada **antes de crear el edificio** (descartada: la prueba omitía el corredor z49), sobre V72 exacta `8c0344e2f3252c7ca13f366ffa726913ec738068`: x10.8–15.6/z50–54; rampa x12–14.4/z47.4–50. El recorrido táctil previo llegó a la parcela y salió: 6,811 comprobaciones / 44.483724 m / 0 fallos; rejilla de 1,284 rayos sobre suelo/cuerpos sólidos originales, cota del terreno .08542–.26064 m. Margen mínimo extra de .85 m respecto de trazados antiguos. Se verificaron vegetación y rutas muestreadas; el corredor histórico z49 no estaba incluido y la QA final detectó el bloqueo.

## Malla y colisión
- `scripts/aurora_harvest_house.gd`: 882 triángulos, 3 superficies opacas, 17 formas de colisión físicas. Piedra mineral y madera reutilizadas de mapas ya acreditados y comprimidos; cubierta de olivo/cobre a dos aguas, costuras decorativas y plantas facetadas originales. Cubierta/rampa comparten sus triángulos de render y física. Cota de suelo .48 m, pendiente máxima de rampa .142327 (≤ .24). Sin terreno, mapas, luces, dependencia, transparencia nueva de edificio ni modificación de colisiones anteriores.
- `scripts/aurora_harvest_staff.gd` y `scripts/aurora_harvest_humanoid.gd`: rutas físicas disjuntas dentro de la parcela, diálogo a distancia/línea de vista y bajo el techo. Dos paletas originales de uniforme, cabello y piel sobre variantes civiles ya acreditadas del rig de 53 articulaciones. Arte protagonista y NPC anteriores intactos. LOD civil limitado a 5,670 triángulos cercanos por persona y 1,360 lejanos. Dos impresiones de contacto reutilizan la malla existente de 36 triángulos cada una (visibilidad dependiente de distancia/calidad).
- `main.gd`: integración local de la parcela, habitantes, diálogo contextual y región de refugio; no se cambia minimapa, menú, condiciones de otras misiones ni estado de economía.

## Verificación
- 30 Hz: 13,157 comprobaciones / 46.6396068 m recorridos con ScreenTouch/ScreenDrag.
- 60 Hz: 14,185 comprobaciones / 46.4797424 m recorridos. Entrada, rampa/suelo, ambos habitantes y diálogos, techo de protección, reacción a tormenta, salida; diálogo no cambia datos ni monedas.
- Verificación estructural previa/posterior: 317 formas antiguas, hash de posiciones/forme/mesh estáticos, trazados y raíces de hierba idénticos. Antiguas mallas visibles 67,200 triángulos y 317 superficies (se excluye solo el nuevo subárbol). Cobertura de rutas originales ampliada para servicios y misiones.
- Vista técnica del edificio, mallas/poses/materiales verdaderos, recorte ilustrativo de la cubierta para visualizar las dos camas. No captura de Android, no evaluación de GPU/PBR completa ni FPS/temperatura del teléfono. El edificio conserva la estética 3D original estilizada de Aurora.

La comprobación de aclaramiento posterior final `v74_legacy_clearance.gd` superó 6,741 comprobaciones / 0 fallos, incluyendo 1,284 rayos de suelo original (excluye el cuerpo del nuevo edificio), trazados de Sair/Nara/ambulancia/observador/policía, recuperación/defensa/resonancia/contratista y radios de recursos. La pendiente máxima medida fue 0.14232688229245.

## Corrección R2 sobre V75
La primera entrada norte invadía el corredor histórico de tránsito z=49. Se mantiene toda la arquitectura y se gira el conjunto 90° al este, con centro (13.2,52.3) y huella x11.2–15.2 / z49.9–54.7; rampa hacia este x15.2–17.8 / z51.1–53.5. El suelo se vuelve a muestrear de forma exacta bajo la rampa; la parcela local y objetos originales mantienen geometría. Los dos trabajadores y el predicado de cubierta usan la misma transformación. La ruta z49 permanece libre de entrada y refugio: no cambian rutas ni colisiones anteriores. Las pruebas de integración histórica se mantienen sin cambios.
