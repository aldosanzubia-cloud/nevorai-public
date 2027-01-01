# V64 — Reconstrucción cooperativa de Aurora

La reparación V61 sigue funcionando con un solo toque cuando el jugador
ha recogido los repuestos y ha llegado a la baliza. Tras esa restauración,
Sena, una técnica del barrio, camina físicamente desde el extremo oeste
hasta su puesto. El jugador puede seguir explorando de inmediato.

Junto a la consola municipal, la acción opcional **Calibrar con Sena**
solamente aparece al haber llegado la técnica y con el jugador a distancia,
en el suelo, sin muros interpuestos y sin otra tarea prioritaria. La consola
pasa de ámbar a verde y Sena reconoce la colaboración. No se vuelve a
consumir el repuesto, no hay premios repetibles y el estado de la baliza
original no depende de esta actividad. La próxima generación de daños
retira al actor anterior e invalida la calibración; se conserva únicamente
un ciclo local de reconstrucción. La intervención es de sesión y no modifica
el guardado ni el saldo, igual que la reparación previa.

El personaje reutiliza las mallas, animaciones Idle/Walk y LOD civiles
debidamente acreditados; no agrega texturas, luces ni sistemas externos.
La consola es malla opaca de cuatro superficies pequeñas sin colisión,
emisión moderada, y se oculta fuera de 15 m. La técnica usa el mismo modelo
de cápsula física de los vecinos y cede espacio al jugador. Pausa mientras
haya modal, suspensión, defensa activa u otra prioridad; al entrar al arena
V63 se conserva la misma instancia del mundo.

Prueba manual: explora la pradera sudoeste; deja pasar una alerta local
(o falla una defensa). Recoge los repuestos, restaura la baliza, espera a
Sena y acércate a la consola situada al oeste de la baliza. Pulsa
Calibrar con Sena y observa el cambio de señal. Los controles y la
exploración normal siguen disponibles.

Prueba automatizada:

```sh
godot --headless --path . --fixed-fps 60 --script tests/recovery_cooperation_smoke.gd -- 30
godot --headless --path . --fixed-fps 60 --script tests/recovery_cooperation_smoke.gd -- 60
```

Los ensayos usan joystick y botones táctiles de la interfaz real; no son una
medición de FPS, temperatura ni calidad de render en un teléfono físico.
