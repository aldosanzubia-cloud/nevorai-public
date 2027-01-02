# Velarias de Aurora (candidata, sin versión ni firma)
Dos animales nativos originales se suman a los lúxidos sin sustituir una función anterior. **Auria** (verde jade, ala de abanico mineral) y **Senda** (acero azulado, acentos cobrizos) recorren de forma autónoma su pradera al oeste de Aurora. Descansan sobre el terreno, despegan, alternan planeo y aleteo, vuelven al suelo durante la lluvia y reaccionan a la proximidad del jugador con un vuelo local de alerta. No siguen al jugador ni son armas, mercancías o recompensas. Sus nombres aparecen al acercarse; no añaden botones ni avisos persistentes. Si los menús, vehículos o incidentes tienen prioridad, suspenden su movimiento y etiqueta. La arena conserva las mismas instancias de Aurora al regresar.

## Límites de la primera especie aérea
- Nido/descanso fijo y no persistente: Auria (-13.6,25.8), Senda (-13.9,30.0), área de centro x[-15,-8], z[24,34]. No hay reproducción, captura, domesticación ni combate con fauna, ni simulación fuera de Aurora.
- Sin cuerpos de colisión, teletransporte de movimiento, rutas automáticas del jugador, guardado, economía, audio externo, servicios, texturas ni permisos nuevos. Deliberadamente no bloquea peatones o vehículos.
- 1,468 triángulos y 4 lotes opacos por ave, 2,936/8 en total; color por vértice, normales suaves, mallas originales, sin sombras ni luces adicionales. Se reutiliza únicamente la matemática de generación de mallas de los lúxidos del propio proyecto.
- Muestreo de suelo local al crear cada ave; si el contexto deja de coincidir o su terreno no admite aproximación bilineal con error de 1.5 cm en nueve puntos de control, no se añade. El cráter guardado está lejos; no se agrega consulta costosa al terreno por fotograma.
- Este primer comportamiento trata las áreas comprobadas como hábitat aéreo libre. La prueba física revisa el suelo y volumen despejado en el recorrido real; las nuevas construcciones futuras deberán mantener este recinto libre o ajustar el hábitat. No es navegación 3D general.
- Arte íntegramente generado por código del proyecto para esta especie. Ningún modelo, textura, marca ni personaje externo.

## Pruebas
En el arranque real de Aurora, caminar con joystick táctil hacia x=-13.6, z=25.8. Observar Auria y Senda en el aire o descansando; acercarse activa su alerta sin acción obligatoria. Abriendo el teléfono quedan en espera y no se superponen etiquetas. Durante lluvia vuelven al suelo. La condición de prioridad del meteorito no añade ni activa un evento propio. La arena continúa accesible y al salir no se reinicia su estado.

`godot --headless --fixed-fps 30 --path native/aurora-pilot --script res://tests/velaria_meadow_touch_smoke.gd -- 30` (repetir 60). Prueba navegación táctil, mallas reales, límites por paso, volumen libre y suelo físico, aleteo, reposo, identidad, clima, menú, prioridad y retorno de arena; estado sintético y archivos de guardado idénticos. El test anterior de lúxidos permanece sin modificación. El test de texturas añade una categoría de recuento exacta para Velarias, restándola de las cuentas anteriores sin alterar los presupuestos de ningún recurso existente.

Las pruebas headless y del paquete de recursos Android no miden FPS, p95, temperatura ni apariencia en un teléfono físico. La vista Blender es una reconstrucción técnica de la malla Godot, no captura Android.
