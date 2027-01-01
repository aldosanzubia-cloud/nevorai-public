# Aurora V32: continuidad de materiales de la avenida

Se reasignan quince caras de `context.json` (tres tramos de calle, seis de acera y seis bordillos) a las superficies escaneadas ya existentes. La reasignación solo se aplica si el SHA de la geometría original coincide. Todos los demás materiales, incluidas cuatro reparaciones de asfalto y diez caras de pavimento sin relación, se conservan. Se reutilizan mapas de color, normal y rugosidad/AO, las coordenadas globales de las UV y el clima existente. No se cambia la malla de terreno, colisión, estado persistente, NPC, banco o interfaces.

- 81.60 m² de asfalto, 33.60 m² de aceras y 1.32 m² de bordillos reciben el material escaneado.
- 30 triángulos reasignados, cero añadidos; 50,516 triángulos y 226 superficies de la escena seleccionada, sin incremento. Cero nuevos archivos de textura.
- 65/65 suites de fuente con Godot 4.8 Compatibility, incluyendo 3,573 validaciones del nuevo test focalizado.
- Comparación independiente V31/V32: 5,821 comprobaciones (simulación 30/60 Hz), 2,236 triángulos de contexto y 117 registros de colisión idénticos; delta UV máximo cero en 54 vértices compartidos. Clima seco, lluvia, secado y compatibilidad de geometría no coincidente comprobados.
- No se midieron FPS ni p95 en Android físico, ni se verificó la salida de GPU. No hay nuevo APK firmado. Esta copia contiene fuente, no instalador.

Desde el directorio del proyecto:

```sh
godot --headless --path . --editor --import --quit
python3 tests/run_smokes.py
godot --headless --path . --fixed-fps 30 --script tests/avenue_material_smoke.gd
```
