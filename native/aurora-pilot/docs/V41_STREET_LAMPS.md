# V41 · farolas de la avenida

Cuatro nuevas farolas de diseño original, con metal mate, pedestal y marcas de mantenimiento, brazo curvo y cabezal facetado con difusor cálido. Sustituyen solo las cuatro luminarias del contexto existente, conservando su ubicación y orientación. Al oscurecerse el cielo por las nubes o tormenta, el difusor aumenta su emisión. No es un ciclo de día/noche ni ilumina físicamente el suelo.

- Contexto exacto: las caras 781–864 (84 caras; 172 triángulos, 132 metal y 40 vidrio) se omiten únicamente con el hash original del contexto y una malla de reemplazo válida. Si no coincide, se mantienen las farolas antiguas.
- El conjunto nuevo tiene 864 triángulos, dos superficies opacas y ningún material/textura externo. Aumento neto de 692 triángulos y dos superficies; escena base seleccionada 55.776 → 56.468 triángulos y 255 → 257 superficies (aprox. 1,24% de geometría base, no FPS).
- Las cuatro cajas originales permanecen, en x ±4,7 y z 15/25. La geometría cercana al cuerpo cabe en su huella de 14 cm; el brazo aéreo mantiene la dirección de la calle. Sin nuevos objetos de física, luces dinámicas o sombras.
- La emisión cambia de 0,035 a 0,72 mediante la actualización de clima existente a 5 Hz, que vuelve al valor de cielo despejado. No se modifica el clima lógico, las partidas, las rutas o el audio.

## Pruebas
Godot 4.8 headless: 7.207 comprobaciones del desarrollador; revisión independiente a 30/60 Hz de física fija: 5.267/5.767 comprobaciones, 51,444/51,311 m de recorrido táctil real en escena entre farolas y cruces, sin fallos ni recuperación. Verificación de las quince superficies de contexto: 2.079 triángulos de posiciones, normales, UV, color y tangentes idénticos a V40 una vez excluidos los 172 originales; opt-out conserva los 2.251 originales. Una prueba separada alteró solo espacios del contexto en una copia de prueba: 39 comprobaciones confirman recuperación, con hash original restaurado. Conserva las 14 texturas de escaneo y todos los contratos de guardado.

La vista técnica es un render Blender de mallas extraídas de Godot; no es captura Android. No se midió FPS/p95/GPU/temperatura en teléfono físico. No hay un nuevo APK firmado.
