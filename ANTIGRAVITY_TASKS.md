# NÉVORAI — tarea vigente de Antigravity

Actualizado: 1 de enero de 2027, hora local de Chihuahua.
Repositorio: https://github.com/aldosanzubia-cloud/nevorai-public

## ACTIVA — AG-061-TRÁNSITO: detalle urbano original del nodo de viajeros

- **Base exacta:** main público V72 `620c3bf070910dd4d58f5266aa0fb5f04155d87d` (o la nueva main verificada si ya cambió antes de comenzar).
- **Rama nueva:** `antigravity/aurora-mobiliario-transito`. Abre un PR contra main; no mezcles ramas previas.
- **Objetivo de Aldo:** un aspecto de videojuego moderno con geometría, materiales y detalles reconocibles, no solo un cambio de color. Conserva el estilo original de Aurora y la fluidez en Android.
- **Alcance:** un conjunto modular de mobiliario e infraestructura exterior del nodo de viajeros, en franjas seguras fuera de puertas y recorridos. Propón señalética física, cajas de servicio, postes o barandales cortos, con formas originales en mineral, metal y patina. Son elementos visuales pasivos integrados al entorno; no añadas sistemas de viaje ni cambies el funcionamiento de la estación.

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
- V72 final verificada; V73 transporte y optimización en pruebas. Dot está preparando detalle propio del Banco/Ayuntamiento, aves y Casa de Cosecha por separado. No dupliques esos trabajos.

Consulta siempre la tarea de `origin/main` antes de iniciar otro encargo.
