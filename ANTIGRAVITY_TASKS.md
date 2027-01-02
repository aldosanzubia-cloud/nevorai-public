# NÉVORAI — tarea vigente de Antigravity

Actualizado: 1 de enero de 2027, hora local de Chihuahua.
Repositorio: https://github.com/aldosanzubia-cloud/nevorai-public

## ACTIVA — AG-061-TRÁNSITO R3: seguridad vertical real del mobiliario

- **Base exacta:** main público V74 `93caab65bec01e2698656de8be8725f1dd7535d0` (o la nueva main verificada si ya cambió antes de comenzar).
- **Rama nueva:** `antigravity/aurora-mobiliario-transito-r3`, desde la main V74 verificada o posterior. Abre PR nuevo; PR69 y PR72 quedan en espera. No fusionar ni sobreescribir las ramas previas.
- **Objetivo de Aldo:** un aspecto de videojuego moderno con geometría, materiales y detalles reconocibles, no solo un cambio de color. Conserva el estilo original de Aurora y la fluidez en Android.
- **Alcance:** un conjunto modular de mobiliario e infraestructura exterior del nodo de viajeros, en franjas seguras fuera de puertas y recorridos. Propón señalética física, cajas de servicio, postes o barandales cortos, con formas originales en mineral, metal y patina. Son elementos visuales pasivos integrados al entorno; no añadas sistemas de viaje ni cambies el funcionamiento de la estación.

### Nueva revisión independiente del PR72 — HOLD y corrección R3

El rediseño R2 `0805e39ad7139155da2436164e3f6e9e539abb55` es un avance: elimina gabinetes bajos y eleva los adornos, presupuestos 732/378 triángulos y tres superficies. Sin embargo se reprodujo **una penetración real al saltar** contra la caja de señalética elevada del oeste. El ensayo independiente sobre V75 R2 caminó físicamente contra la fachada y saltó con el control normal; pies (-22.32701, 1.466055, -0.269901), extremo superior cápsula y=3.116055. La cara inferior plana del módulo está a y=3.10, dentro de esta huella: **penetración de 0.016055 m**, no una aproximación AABB falsa. El salto observado alcanza +0.7213 m, no el +0.66 m supuesto, y el terreno del lado oeste llega aproximadamente a .813–.858m (fuera de la muestra central).

No se integra PR72 hasta resolverlo. Rediseña la ubicación/altura de **todos** los detalles elevados mediante máximos reales de superficie accesible y cápsula en saltos reales (incluye marcha + salto, aproximaciones de lado, z oeste y norte, ambas tasas y perfiles, terreno/rampa). Exige margen positivo mínimo de .10m respecto al extremo superior físico observado. Un mínimo y≈3.35 puede ser punto de partida, no valor fijo: comprueba geometría real y colisiones; si la altura oculta el letrero o techo, rediseña el motivo o desplázalo a una superficie segura, no lo borres sin ganancia equivalente. No pongas colisiones nuevas ni limites el salto; no modifiques jugador, cámara, puertas, señalética, clima o lanzadera. Reutiliza soportes/arte seguros de R2 y conserva la mejora visible.

**Prueba correctiva R3:** usa el salto real por entrada táctil, no una altura manual/sintética, en cada módulo alcanzable y bordes del relieve. Una aproximación bloqueada por pared no puede saltarse comprobación de proximidad: registra ubicación real, y de pies, ápice, radio, cara exacta y separación. Prueba descenso normal y alternativa bloqueada, bloqueo total, camino físico al vivero y todas las mismas vistas de Ahorro/Equilibrado/Alto. Conserva presupuesto ≤1,200 tris cerca/600 lejos, 3 superficies, cero luces/sombras/colliders nuevos; registra diferencias y limitaciones. Si no puedes garantizar margen y mejora visible, descarta solo el módulo inseguro. Mantén el resto de criterios AG061. El PR69 original también continúa HOLD.

### Revisión independiente del PR69 — corregir antes de integrar

La aportación `2be361501fe43c9a61c522d7ba43c23784f36627` tiene arte útil y presupuesto bajo (720/296 triángulos / 3 superficies), pero queda **HOLD** por dos problemas comprobados:

- La estela sur y gabinete tienen volúmenes visuales accesibles sin colisión (penetración de cápsula medida ~0.202 m en plinto, ~0.108 m en panel; barandal oeste ~0.107 m). El gabinete norte se atraviesa de forma continua al caminar junto a él. La ruta de prueba original V72 hacia vivero atraviesa la nueva lanzadera de V73; también falla sin muebles. No pongas colisiones nuevas ni ocultes la falla.
- Se ensayó una corrección técnica aplanada (profundidad 1–15 mm y rail dentro de la barrera), pero el panel teal original sobresale 40 mm y oculta casi todo el arte frontal. La mejora resultante queda demasiado tenue. **No integrar la corrección sin rediseño visible**.

Rediseña los motivos sobre la verdadera superficie visible de los paneles preexistentes, sin nueva intrusión funcional. Evita z-fighting, relieve inalcanzable que queda oculto y geometría gruesa accesible. Alternativa válida: redirigir motivos a superficies sólidas altas (por encima de la cápsula y fuera del rótulo/puerta) o zonas no accesibles sin crear barreras. Usa grabados/modelos ligeramente elevados y contraste mineral/pátina, con forma reconocible desde cámara jugable; no reduzcas a un mero cambio de color. Si no hay ganancia visual clara, descarta el módulo.

**Pruebas adicionales obligatorias:** compara base real V73 y R2 con cámara idéntica (frente, oeste, norte) en Ahorro/Equilibrado/Alto. Comprueba distancia contra geometría real de las superficies y contra cápsula del jugador en recorrido táctil por los bordes del panel/rail; ningún volumen visual sólido nuevo se puede atravesar. Conserva los apoyos, puertas y rampa. Usa la ruta real del test `v73_civil_shuttle_touch.gd` y prueba subir, parada estación, descenso normal (lado oeste cerca de x=-17.55), lado preferido bloqueado con alternativa válida, y salida al Vivero: comprueba cápsula y mallas visibles en x,y,z de la transición y del punto de salida. No fuerces descenso si no hay espacio. Las salidas deben seguir siendo utilizables y orientables en Ahorro. Conserva pruebas previas verificadas, ajusta únicamente la ruta fixture que cruzaba la lanzadera documentando la causa. No sustituyas la geometría nueva por un presupuesto inventado ni elimines controles existentes.

Publica capturas de prueba reales o diagramas técnicos claramente etiquetados, y un registro de colisiones y distancias antes/después. Mantén la arquitectura general, restricciones de materiales, presupuesto y resultados medibles de abajo; no rehagas estación ni transporte.

### Resultados esperados

1. Audita la geometría y las colisiones actuales y el recorrido de la lanzadera Alba si ya está en main. Si sigue en integración, conserva libre todo el corredor x=-16.35, z=-8.32 a 1.62, incluida su envolvente x=-16.92 a -15.78 y salidas laterales; no sitúes mobiliario en esas zonas ni en rutas de T-07, Maia, Oren o ambas puertas. El integrador decidirá la compatibilidad final con V73. Respeta también la pradera, el vivero y caminos existentes.
2. Crea detalle real de primer plano: bordes, espesores, uniones y superficies con material apropiado. Mantén al menos 0.20 m de margen respecto a obstáculos y paso peatonal; cada base debe estar asentada en la malla visual del terreno correcto, comprobada con sondas/rayos y no solo una fórmula aproximada. Evita elementos que parezcan atravesables siendo sólidos: adhiere los detalles a soportes existentes o sitúalos fuera del espacio jugable. No añadas colisión ni bloqueos nuevos.
3. Máximo 1,200 triángulos adicionales cercanos, 600 lejanos y tres superficies opacas. Ahorro mantiene como máximo la complejidad anterior; Equilibrado y Alto usan LOD con histéresis de al menos 4 m. Reutiliza materiales y atlas autorizados; cero luces dinámicas, sombras nuevas, texturas nuevas, dependencias o permisos. No copies modelos ni marcas de otros juegos.
4. No modifiques Banco, Ayuntamiento, vegetación del PR66, Casa de Cosecha, aves, fauna, personaje, terreno, clima, economía, guardados, HUD, controles, vehículos ni otras mecánicas. No cambies la malla o rutina de la lanzadera. Conserva las geometrías de colisión, alturas, posiciones y rutas anteriores exactamente.
5. Verifica desde cámara de juego, con imágenes comparables en igual posición, distancia, perfil y clima. Comprueba perfil Ahorro y LOD 22/38 m, apoyos reales, ausencia de ocultación de puertas y colisiones. Prueba 30/60 Hz el recorrido táctil de estación y, si V73 ya está en base, subir/bajar de lanzadera, esperar parada y caminar al vivero. Asegura que el cambio es visible sin estorbar.

### Entrega y criterios

- En el PR, lista archivos exactos, mallas y presupuesto antes/después, pruebas y limitaciones. Si usas reconstrucción técnica, etiquétala; las cifras de CPU Linux no son FPS Android. No declare rendimiento de teléfono sin medición real.
- Conserva el motor Godot 4.8 Compatibility y la exportación ARM64. No publiques APK, no cambies firma ni main. Regenera el manifiesto de fuentes; no incluyas datos reales, claves ni material sin licencia. Espera revisión independiente.
- Referencia de metodología: [GameFactory-3A](https://github.com/OpenDCAI/GameFactory-3A) solo como documentación de QA; no instalar dependencias, modelos GPU, adaptadores o APIs. Usa Blender/Godot nativos y herramientas ya disponibles.

## Estado de colaboraciones

- AG-050-ARTE: PR #50 revisión `377a4ad` integrada selectivamente en V68.
- AG-050-OPT: [PR #56](https://github.com/aldosanzubia-cloud/nevorai-public/pull/56) revisión `aa254541b831429b33210dfab0e22104756917ee` aprobada selectivamente para el contrato actual; protección local adicional de transformación de suelo y lanzadera Alba incluidas en V73 en pruebas. No fusionar la rama directamente.
- AG-060-VERDE: [PR #66](https://github.com/aldosanzubia-cloud/nevorai-public/pull/66) revisión `159f04f040aee33d8879678798847d539f45267e` aprobada para integración selectiva tras V73. 27 plantas en cuatro arquetipos, 1,448 triángulos cerca/684 lejos y tres superficies paginadas; 1,776 sondas de apoyo real sin flotación y 231 comprobaciones de histéresis. Terreno físico, rutas, guardados y 240 raíces anteriores conservados. Pendiente prueba completa del APK integrado; no fusionar el PR directamente.
- V74 detalle y vegetación ya entregada y verificada; V75 nueva Casa y aves en pruebas por el integrador. PR69 y PR72 HOLD hasta R3 revisada. Dot está preparando detalle propio del Banco/Ayuntamiento, aves y Casa de Cosecha por separado. No dupliques esos trabajos.

Consulta siempre la tarea de `origin/main` antes de iniciar otro encargo.
