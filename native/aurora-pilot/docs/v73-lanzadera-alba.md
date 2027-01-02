# V73 — Lanzadera civil Alba

Pequeño servicio autónomo local, original de NÉVORAI, entre la Estación de Viajeros R3 y el Vivero del Alba. No se presenta como un viaje interplanetario, sistema de transporte real, arma o simulación de tráfico general. Sin pagos, contratos, recompensas, servidor o nuevo dato persistente.

## Itinerario y uso

- Ruta secundaria corta, separada de la calzada y senderos previos: centro x=−16.35, paradas z=.60 y z=−7.3 (7.9 m entre paradas). Salidas peatonales al oeste de la estación y este del vivero, a cerca de 1.2 m del vehículo, con alternativas locales solo si el piso y espacio son reales.
- El servicio va y vuelve físicamente mediante barridos `CharacterBody3D.move_and_collide` sobre las alturas de soporte comprobadas, sin deslizamiento lateral o reasignación de coordenadas del vehículo, con velocidad máxima de 2.1 m/s (7.56 km/h), aceleración acotada, y espera en cada parada. Se detiene ante colisiones y obstáculos; no desplaza al peatón, no atraviesa edificios y no salta a un destino.
- El vehículo se reconoce por su cabina de mineral/teal, remates de cobre, ventanas opacas, cuatro ruedas visibles y rótulos ALBA. Un cuerpo físico de 1.14 × 1.53 × 2.04 m coincide con el volumen de la cabina y ruedas.
- **Subir a lanzadera** solo cuando realmente está al lado del jugador, a nivel del terreno y detenido en parada. La entrada y salida pasan por una transición local de .42 s; durante el viaje la posición del pasajero sigue el cuerpo físico actual. Joystick no conduce la lanzadera; cámara libre, espera voluntaria. **Bajar de lanzadera** solo detenido con validación de piso, cápsula y línea local libres. No hay salida forzada ni cambio de saldo. Una obstrucción sostenida de 1.5 s permite bajar si se valida una salida local libre.
- El servicio no inicia nuevo tramo en tormenta eléctrica; si ya está en marcha, baja velocidad hasta una parada real. Los menús y suspensión/arena conservan el estado de sesión, sin progreso oculto. La prioridad sanitaria, meteorito, defensa y otros compromisos bloquean nuevas entradas. Un pasajero puede descender si hay espacio local verificable en una parada de seguridad; de lo contrario el vehículo continúa despacio hacia la parada real para evitar encerrar al usuario.
- La cabina cubre al pasajero sentado mediante las reglas climáticas, audio y salud existentes; no cura daño. Sin viaje obligatorio ni acciones superpuestas a otro sistema. El rover civil antiguo conserva su controlador, modelo, audio y sitio exactamente; la ambulancia queda intacta.

## Terreno y presupuesto

Verificación de instalación: 248 consultas físicas de envolvente, piso y salidas, 41 muestras de envolvente ampliada (1.42 m de ancho para el cuerpo de 1.14 m) en el corredor, esquinas de soporte y ambas salidas de parada. Las alturas raycast del soporte se interpolan en el barrido; un rayo actual confirma piso/altura sin corregir la coordenada lateral. La configuración solo se habilita en el estado R3 y vivero existentes; ante alteración geométrica que impida el corredor, se oculta sin crear una barrera nueva. Cero solapamientos de instalación. Las pruebas registran grado longitudinal máximo y normal de terreno. La huella barrida (x −16.92..−15.78, z −8.32..1.62) no invade rampas, Oren/Maia, senderos, la patrulla de T-07 ni césped original.

Geometría original 1,136 triángulos y 6 superficies opacas (dos tandas y cuatro ruedas animadas); no luces, texturas, sonidos ni NPC nuevos. Un cuerpo de colisión, dos rótulos de parada y dos rótulos de cabina; únicamente actualizaciones de ruedas cercanas. No medición real de FPS, GPU, térmicas, batería o dispositivo. Las dos puertas de regresión de presupuesto miden el nuevo subárbol de forma separada y conservan los totales exactos de las versiones antiguas.

Prueba de fuente `tests/v73_civil_shuttle_touch.gd` desde el shell real: movimiento por pantalla táctil, espera ante un obstáculo físico de prueba, eliminación de obstáculo y reanudación, llegada a parada, entrada voluntaria, viaje, salida local validada, tormenta/menús y guardas prioritarias de salud/meteorito en estados sintéticos sin daño real, conservación de partida y copia, retorno de arena. No afirma instalación o ejecución en un teléfono.

Resultados Godot 4.8 headless R5: 30 Hz 12,487 comprobaciones, 120.491806 m a pie, 10.319587 m como pasajero (incluye entrada/salida local), 63.173344 m de servicio; 60 Hz 22,439 comprobaciones, 120.370744 m a pie, 10.323825 m pasajero, 62.995250 m servicio. Ambas alcanzaron físicamente el Vivero y regresaron a la arena. Grado máximo .011309. La ubicación inicial z=−9 se descartó por coincidir con la patrulla de T-07; el destino definitivo z=−7.3 preserva el corredor original.

## Optimización de Velo Gris
Integración selectiva del PR #56 auditado: caché del suelo por transformación completa, comprobación de postura horizontal, interpolación con índice espacial; elimina actualizaciones redundantes de LOD. Las pruebas incluyen 30/60 Hz, cambio de transformación y colisiones reales; no equivalen a FPS de Android.

## Optimización de Velo Gris
Integración selectiva del PR #56 auditado: caché del suelo por transformación completa, comprobación de postura horizontal, interpolación con índice espacial; elimina actualizaciones redundantes de LOD. Las pruebas incluyen 30/60 Hz, cambio de transformación y colisiones reales; no equivalen a FPS de Android.
