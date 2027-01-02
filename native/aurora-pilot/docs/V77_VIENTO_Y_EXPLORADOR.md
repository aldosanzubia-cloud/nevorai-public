# V77 — Viento de Aurora y el explorador

## Jugar
En el marcador noroeste elige «Observar tornado», o entra físicamente a la Estación de Viajeros y elige «Iniciar en refugio». El evento ficticio y voluntario comienza con aviso, espera si la observación no está en zona segura y pasa a clímax y disipación. Registra el objetivo de observación/refugio durante la sesión. Se puede cancelar o repetir sin sanción. No causa daño, destrucción, teletransporte ni cambios de dinero, XP o partida; no es orientación meteorológica real. El tornado no se activa de forma espontánea y no sustituye la tormenta eléctrica ni el meteorito existentes.

## Arte adaptativo
Rostro y cabello originales del explorador refinados, de 788 a 1,770 triángulos solo en Alto cercano (+982). Mismo rig, cuello, animaciones, vestuario, mochila, materiales y superficie; no añade texturas. Equilibrado, Ahorro y distancia conservan la malla anterior. El efecto tornado estilizado combina columna, bandas, nube baja, polvo acotado, aviso y huella temporal: 1,138 triángulos base, sin nuevos cuerpos físicos, luces, texturas o audio. Ahorro conserva columna opaca y nube sin giro, bandas ni polvo. El viento local del evento se restaura al finalizar, al pausar o al cancelar; las alertas urgentes conservan prioridad. Las mejoras V76 de Nara y los Lúxidos permanecen intactas.

## Validación previa a la congelación
Godot 4.8, Compatibility, controles táctiles simulados físicamente: rostro 30/60 PASS 905,424/905,956 comprobaciones y tornado 30/60 PASS 9,023/14,156. Prueba combinada sobre recursos exportados PASS 9,025: durante el clímax Ahorro usa cabeza original y Alto cercano a 3.962 m usa detalle. Corredor histórico 7,329 comprobaciones y 1,284 rayos sin fallos. Presupuestos de textura/geometría anteriores pasan; los registros 60 Hz de fuente y recursos coinciden. La validación fue sobre código y recursos, no en un dispositivo Android físico. Esta copia contiene solamente código fuente sin firma ni instalador; las mediciones de rendimiento en un teléfono físico siguen pendientes.

Referencias de desarrollo: [tornado](v78-viento-de-aurora.md) y [cabeza del explorador](HERO-CLOSE-HEAD-STUDY.md).
