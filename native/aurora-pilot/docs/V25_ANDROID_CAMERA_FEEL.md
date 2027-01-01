# Aurora V25 — Movimiento y cámara adaptativos

Integra la aportación de Antigravity en [PR #3](https://github.com/aldosanzubia-cloud/nevorai-public/pull/3), revisión eae0a2a117878b0fd7baa7a1db84116930b78a98 sobre V24, con correcciones independientes de integración. El jugador recibe curva táctil progresiva con zona muerta, cámara suavizada y encuadre adaptativo interior/exterior, transiciones diferenciadas de las tres animaciones existentes, inclinación limitada del cuerpo, búfer de salto y tiempo de gracia al salir del suelo. No hay nuevos clips de salto, colisionadores, modelos, permisos, luces ni activos.

## Correcciones de integración

- La dirección del movimiento usa la misma orientación suavizada que la vista visible. En el PR original, una maniobra simultánea de joystick y tres giros produjo una diferencia de unos 80.7° entre velocidad inicial y vista visible. Se mantiene la inercia existente; se sincroniza la referencia de aceleración con el encuadre.
- Se conserva el ángulo total de un gesto válido al agruparse eventos táctiles, y se limita una muestra anómala o fuera de zona; muestras no finitas se descartan. La prueba adversaria detectó que el PR original daba 0.7 frente a 1.5 radianes para el mismo gesto de 300 px dividido en 1 o 3 eventos.
- Se elimina la traslación descendente del cuerpo completo en el aterrizaje que hundía las botas en el suelo. Se conserva la inclinación limitada y sus transiciones; no se afirma disponer de una animación nueva de salto.
- Cerrar un modal mientras se presiona salto no debe disparar un salto retenido. Los estados de salto pulsados durante un modal se bloquean hasta soltar la tecla; se permite una pulsación nueva después de cerrar.

## Evidencia y límites

56/56 pruebas generales de la copia pública, más la prueba de cámara a cadencia fija de 30. Sobre la fuente privada equivalente y sus recursos APK exactos pasaron 40/40 pruebas independientes cada una. La revisión independiente evaluó rutas físicas con controles sintéticos, barridos de cámara interior en cuatro edificios, equivalencia de eventos y contacto de pies al aterrizar. Se muestrearon 576 posiciones de cámara en mercado, clínica, depósito y taller, sin oclusión física ni solapamiento de la esfera de cámara en los puntos probados. Pruebas headless a frecuencias simuladas de 30 y 60; no equivalen a FPS medidos en Android. Las colisiones y estructuras previas permanecen intactas. No se afirma perfección de animaciones, ausencia de todo clipping posible o sensación comprobada en un dispositivo físico.

El siguiente trabajo de colaboración propuesto es adaptar el panel de calidad para liberar el espacio táctil de cámara en pantallas pequeñas. Cualquier ajuste de locomoción posterior debe evitar romper estas pruebas.
