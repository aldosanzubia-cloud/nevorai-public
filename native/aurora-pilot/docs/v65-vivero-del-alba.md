# V65 — Vivero del Alba

En el noroeste de Aurora se construye un vivero cívico original de 20 m², con
una rampa minera de 2,7 m, cubierta real de cobre y mineral verde azulado, dos
camas de cultivo elevadas y un pequeño pedestal de riego. El nuevo edificio
recupera un terreno vacío que no ocupaban los senderos, el depósito o los otros
sitios de exploración.

Desde la avenida ve hacia el norte por el sendero de los jardines, gira al
oeste hasta el nuevo vivero, entra por la rampa oriental y acércate al pedestal.
La acción **Regar vivero** pone en marcha una intervención voluntaria: se
encienden dos canales turquesa, los brotes antes secos aparecen hidratados y
el cartel físico muestra el resultado. No pide dinero ni entrega objetos o
experiencia, no bloquea ninguna misión y no altera el guardado. Es un estado
local de la sesión, preservado durante el regreso de la arena opcional.

La interacción exige proximidad, contacto con el suelo, estar sobre la
cimentación y línea física de visión al pedestal. Los controles prioritarios,
la pausa, las pantallas modales, el rover y la defensa tienen prioridad.
La misma cubierta física protege del clima, con cámara y audio interior.

Se reutilizan los materiales de concreto CC0 acreditados; no hay nuevas
texturas, luces dinámicas ni dependencias. La geometría está en cuatro lotes
(1428 triángulos incluyendo ambas variantes de brotes, de las cuales solo
una se muestra), 25 formas de colisión y una rampa de pendiente máxima 0,20.
La prueba real de entrada, riego, refugio y salida usa el HUD táctil.

```sh
godot --headless --path . --fixed-fps 60 --script tests/nursery_touch_smoke.gd -- 30
godot --headless --path . --fixed-fps 60 --script tests/nursery_touch_smoke.gd -- 60
```
Los ensayos no son una medición de FPS en un teléfono físico.
