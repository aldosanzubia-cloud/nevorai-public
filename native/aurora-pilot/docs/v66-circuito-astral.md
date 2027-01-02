# V66 · Prueba de resonancia de Lúmina

En el norte de Aurora, cerca del sendero al vivero pero en su propia
pradera, aparece una pequeña constelación espectral opcional. Acércate al
rótulo violeta **Prueba de resonancia**, situado en ((-6,-12)), y toca
**Iniciar resonancia**. Nada comienza solo.

Sigue con el joystick la luz ámbar numerada: el fragmento actual se mueve
lateralmente y queda verde al alcanzarlo físicamente a pie y sobre el
suelo. Los dos siguientes aparecen más tenues y su posición no permite
saltarse el orden. Hay 22 segundos para formar los tres puntos de la
constelación; la cuenta y el movimiento se detienen mientras una
interfaz modal o actividad prioritaria ocupa el juego. El rótulo final
y las tres luces verdes celebran el éxito durante cinco segundos.
Si termina el tiempo, si prefieres cancelar o abandonas el campo, puedes
volver al inicio y repetir cuando quieras.

La prueba no altera la vida, el saldo, los premios, el inventario, los
archivos de partida ni las misiones antiguas. Conducir interrumpe el
intento. El acceso a la arena conserva el mundo de Aurora y su estado de
sesión. No se teletransporta al jugador ni a los NPC.

Los anillos y las gemas son luz espectral atravesable, no instalaciones
sólidas. Usan 192 triángulos en ocho superficies reutilizando dos
mallas originales procedimentales, sin partículas, texturas, focos ni
dependencias nuevas. El arte permanece oculto fuera de 13 m del inicio.
El fragmento activo tiene un desplazamiento determinista de ±0,72 m;
el reloj, la posición visible y la condición de alcance utilizan el
mismo paso físico. La colisión y el suelo de Aurora no se modifican.

Pruebas desde el HUD real en escritorio, a 30/60 Hz:

```sh
godot --headless --path . --fixed-fps 60 --script tests/resonance_touch_smoke.gd -- 30
godot --headless --path . --fixed-fps 60 --script tests/resonance_touch_smoke.gd -- 60
```

Estas pruebas no miden los FPS ni constituyen capturas de un Android
físico.
