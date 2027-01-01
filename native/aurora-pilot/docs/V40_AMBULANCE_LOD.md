# V40 · detalle adaptativo de la ambulancia

Esta mejora optimiza la geometría del vehículo existente de V34–V39 para reducir el trabajo visual a distancia en Android, sin cambiar su comportamiento. No incorpora código ni imágenes de una propuesta externa.

- Cerca: el modelo de V39 permanece exactamente igual, 1.110 triángulos en nueve superficies.
- Lejos: solo las cuatro ruedas cambian su malla compartida de 12 a 8 segmentos, sin radios pequeños; 180 → 112 triángulos por rueda. Se mantienen radio, anchura, posición, materiales, colores, biseles y giro. Total del vehículo: 838 triángulos (272 menos; 24,5 % de la ambulancia, no de toda la escena).
- Ahorro entra en detalle reducido a 13 m, vuelve al detalle cercano a 10,5 m; Equilibrado a 18/15 m. Alto conserva detalle completo. Se usa el menor de las distancias a cámara y jugador; la histéresis evita alternar cerca del umbral. Los modos inválidos y observadores no finitos conservan detalle completo.
- Una malla adicional compartida, de 336 vértices; sin nodos de dibujo adicionales, luces, texturas, colisiones ni dependencias. Las dos mallas se construyen una vez; cada transición cambia cuatro referencias, no crea recursos.
- Permanecen las rutas, el barrido de seguridad, la atención voluntaria de Nara, la sirena según movimiento, la caja física y el formato de guardado.

## Verificación

En Godot 4.8, pruebas de fuente headless: 1.468 comprobaciones de geometría y LOD del desarrollador; revisión independiente 4.113 y 4.147 a 30 y 60 Hz reales de física fija. Se compararon las huellas de las nueve piezas de V39 con el resultado cerca, después de alternar la malla; todas coinciden. Pruebas de distancias, cambio de calidad, radio y material de rueda, giro, marcha, obstáculo real, sirena, llegada, retorno y ausencia de cambios en el guardado. La regresión de ambulancia/atención/teléfono conserva 15.201 y 26.296 comprobaciones a 30/60 Hz.

La comparación visual usa mallas extraídas de Godot y renderizadas con Blender, a igual cámara y escala, no una captura de teléfono. La reducción de geometría está medida; FPS, p95, temperatura y coste GPU en un teléfono no están medidos. El modelo sigue siendo un piloto estilizado. No se ha generado un nuevo APK firmado.
