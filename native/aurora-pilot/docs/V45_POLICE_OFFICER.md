# V45 — Iria Ríos, guardia cívica de Aurora

El personaje ocupa el puesto físico de recepción de V44. Usa el modelo original de 53 articulaciones, uniforme azul propio, cuatro niveles de detalle y animaciones Idle/Walk. Su desplazamiento se limita al sector de personal, detrás del mostrador: vuelve al puesto al detectar visitantes y permite hablar solo desde la zona pública de atención, con visibilidad física a través de la ventanilla. En clima lluvioso orienta al refugio y a la clínica; ante el meteorito ofrece información local del juego. No hay combate, patrulla vehicular, llamadas reales, permisos ni cambios de guardado.

## Verificación
- Evaluación independiente: 37,768 comprobaciones a 30 Hz y 46,375 a 60 Hz sin fallos; 135.857/135.557 m recorridos con eventos táctiles del motor, guardia 11.841/11.999 m con 1,880/3,737 muestras físicas. Colisiones, apoyo, ventanilla, botón de diálogo, clima y salida; datos y archivos de partida sintética idénticos tras conversar.
- Regresión V44: 33,273/35,162 comprobaciones sin fallos, y 10 comprobaciones de desactivación segura con parcela incompatible.
- Pruebas de implementación: 5,858/11,504 comprobaciones. Geometría nueva: 1,360 triángulos lejanos (2 superficies), 2,834 Ahorro, 5,670 Equilibrado, 10,554 Alto cerca. Escena al inicio: 61,398 triángulos seleccionados / 270 superficies.
- No se añadió textura, luz, sombra dinámica ni esquema de datos. La prueba headless no mide FPS, GPU o temperatura del teléfono.

Ejecutar `tests/police_officer_touch_smoke.gd` y `tests/police_officer_independent.gd` a 30 y 60 Hz, pasando la frecuencia tras `--`, con `--fixed-fps` del mismo valor y un entorno de guardado aislado.
