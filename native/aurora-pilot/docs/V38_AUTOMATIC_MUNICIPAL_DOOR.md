# Aurora V38 — puerta automática del Ayuntamiento

## Alcance

El edificio recorrible V37 conserva su estructura, suelo, ventanilla, Elena y sistema municipal. El acceso este de 2.90 m recibe cuatro hojas acristaladas de 0.725 m con marcos y guía superior. Dos hojas se desplazan por cada lado, en dos carriles delgados exteriores; se apilan fuera de la abertura sin modificar las paredes ni el trazado de la avenida. Cada hoja tiene su propia colisión de caja y ambas posiciones extremas siguen la misma geometría visible.

La apertura progresiva empieza al acercarse el jugador; la detección protege también a los NPC en la zona del umbral. El cierre espera una zona libre y se vuelve a abrir ante un personaje. La prueba del volumen de barrido impide mover las hojas contra un actor. No hay desplazamiento por una plataforma móvil. Si una hoja no puede avanzar sin contacto, espera. No se modifica el estado persistente ni se añaden dependencias, permisos, recursos de textura o luces.

## Prueba manual

1. Camina hacia el acceso este del Ayuntamiento desde la avenida.
2. Observa la apertura, entra y solicita atención en la ventanilla; no hay un botón adicional ni debe desaparecer la colisión.
3. Quédate un momento en el umbral y luego aléjate; observa el cierre.
4. Regresa mientras se cierra. Debe volver a abrirse y dejarte entrar.
5. Repite la ruta a la clínica y al banco; la posición de los edificios anteriores no cambia.

## Limitaciones

La verificación se realiza sobre la escena nativa de Godot 4.8 con Compatibility en modo headless, perfiles y partidas de prueba aislados. La comparación visual técnica emplea las mallas reales de Godot y no es una captura del juego en un Android. No mide GPU, FPS, temperatura ni autonomía de un teléfono real. El preset Android permanece sin firma; no sustituye un instalador anterior.

## Resultados aislados a 30 y 60 Hz

- Apertura: 0.68 s desde la activación; retardo de cierre 1.4 s y recorrido de cierre 1.0 s, siempre sujeto a la detección libre. Distancia de activación del jugador: 3.1 m. No se conservan estados de puertas al reiniciar.
- Geometría adicional: 272 triángulos, 4 colisiones físicas de hoja, 9 superficies visibles; un único recurso de malla de hoja compartido y una guía. Las cinco superficies originales del conjunto edificio/mostrador y tres rótulos se mantienen idénticos.
- Prueba de implementación: 273/508 comprobaciones, recorridos táctiles de 28.7498/28.6006 m.
- Prueba independiente: 629/1140 comprobaciones, recorridos táctiles de 50.1840/50.0983 m. Incluye rayos y cápsulas en el acceso, velocidad máxima, entrada, salida, espera de 8 s en umbral, llegada de un NPC ficticio durante el cierre, ausencia de desplazamiento forzado y guardado sintético idéntico en bytes tras ciclos y recarga.
