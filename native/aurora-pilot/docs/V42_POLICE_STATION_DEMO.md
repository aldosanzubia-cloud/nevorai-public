# V42 · comisaría de Aurora: demostración recorrible

Adaptación revisada de la arquitectura aportada en el [PR público #25 de Antigravity](https://github.com/aldosanzubia-cloud/nevorai-public/pull/25), commit 2cf9974dc50e26e79c17ac1dae9602aa34e25368. Conserva su diseño y materiales de escaneo CC0 ya presentes, sin traer sus capturas, controlador de puertas, código de demostración, manifest o dependencias. Elimina ejecución de editor @tool, puertas móviles y luces dinámicas de la construcción. Acceso frontal abierto y lateral de futura bahía cerrado; sin bay activa. Se creó una demostración local propia con el explorador, controles, HUD y cámara existentes.

**Estado: escena independiente**, no instalada todavía en el mapa de Aurora. Recepción, sala de espera, oficina, rampa, tragaluz y marcadores para servicios futuros. No hay NPC policías, vehículos, llamadas, gobierno ni actividad policial funcional. El mapa principal y guardados conservan las mismas coordenadas/archivos/lógica. La comisaría no añade permisos ni Internet.

## Cómo probar
Abre scenes/aurora_police_demo.tscn en Godot 4.8 Compatibility y ejecuta F6; o ejecuta desde el proyecto:
```sh
godot --path . res://scenes/aurora_police_demo.tscn
```
Joystick izquierdo en pantalla, arrastre derecho para cámara, salto; WASD/flechas, clic derecho+ratón y espacio en escritorio. El jugador empieza fuera y puede subir la rampa, cruzar el pórtico, recorrer ambas salas y salir. La demostración no carga ni guarda una partida personal.

## Coste y pruebas
- 3.158 triángulos cerca / 2.498 lejos, 9 superficies de malla más 5 rótulos, 98 formas estáticas en un cuerpo. Oficinas y mobiliario, texturas ya incluidas. 8 marcadores de servicio y 6 de patrulla preparados, verificados mediante cápsula y soporte; no NPC activos. Distancia a la huella de la edificación y la cámara para LOD con histéresis; los materiales y la física permanecen estables. No luces dinámicas ni nuevos emisores de sombra en el edificio; la escena de prueba tiene una luz direccional neutra sin sombras.
- Prueba del desarrollador: 9.825/10.122 comprobaciones a 30/60 Hz de física fija, 34,909/34,494 m de movimiento por controles táctiles. QA independiente: 29.178/29.728 comprobaciones, 34,575/34,566 m reales de la demostración, entrada, espera, recepción, oficina y salida, cámara con gesto derecho, 27 rayos de apertura tanto de malla como física, 0 obstrucciones, ventanas y tragaluz sólidos, salida lateral cerrada, 14 marcadores comprobados, histéresis y guardado del mapa original byte idéntico. Regresión original: 84 pruebas de fuente.
- El análisis espacial probó 43.608 posiciones cardinales posibles en el mapa actual con margen y reserva de rutas; ninguna encaja dentro de esas condiciones. La candidata SE cruza la patrulla de Aylin y NW la de T-07. No se recortan rutas para forzar la ubicación. La recomendación para la siguiente etapa es una zona urbana adicional de 500 m² al este, pendiente de creación y pruebas.

Evidencia visual: mallas extraídas del Godot final renderizadas en Blender, no captura de Android ni medición de FPS, p95, GPU o temperatura. Sin APK nuevo firmado.
