# Aurora V39 — acceso automático de la clínica

## Alcance

La clínica ya recorrible recibe dos hojas físicas de vidrio, marco y guía superior en su entrada oeste. El acabado distingue la institución sanitaria del Ayuntamiento. Se reutiliza el controlador de puertas con una configuración propia. El movimiento de las hojas conserva la rampa, el espacio de entrada, la ventanilla de atención, las rutas y la geometría de V38.

La presencia cercana activa la apertura. El cierre se espera hasta que el umbral esté libre y se revierte ante personajes. La puerta no representa la atención médica ni inicia tratamientos. La clínica conserva su procedimiento existente, la atención con consentimiento y el servicio de Nara y la ambulancia.

## Prueba manual

1. Acércate a la clínica desde la avenida. Observa ambas hojas que se separan.
2. Sube la rampa, detente en la entrada y entra hasta la recepción.
3. Si el personaje necesita atención, actívala tú mismo con la acción contextual; abrir la puerta no cura por sí solo.
4. Sal, espera el cierre y vuelve a acercarte; comprueba la reapertura.
5. Regresa al Ayuntamiento para comprobar que sus cuatro hojas siguen funcionando.

## Límites

La verificación del código utiliza el motor nativo Godot 4.8 en modo headless y partidas sintéticas. La comparación visual utiliza las mallas reales del motor, no una captura Android. No ofrece FPS, p95, GPU, temperatura o batería medidos en un teléfono. No se modifica la identidad de firma ni se publica un instalador nuevo.

## Resultados

- Dos hojas de 1.22 m, carril exterior x=5.685; z de cierre 32.69/33.91 y de apertura 31.46/35.14. Luz de paso física completa. Borde inferior .188 m ajustado a rampa visual, superior 2.715 m; barrido sin intersecciones con la fachada. Se conservan el rótulo y la cruz médica original.
- Presupuesto añadido fijo: 148 triángulos, 5 superficies visibles y 2 colisiones de caja; ninguna luz dinámica, sombra nueva o mapa de textura. Las 18 superficies de fachada/arte clínico y 2 rótulos seleccionados para la comparación permanecen idénticos.
- Prueba de implementación: 286 y 527 comprobaciones a 30/60 Hz, recorridos táctiles de 28.2114 y 28.1263 m.
- Revisión independiente: 935 y 1727 comprobaciones a 30/60 Hz, 74.5386 y 74.4460 m. Incluye 27 rayos de oclusión física cerrada, cápsula por el hueco abierto, cierre interior, 7 segundos en el umbral, reversión por NPC, bloqueo del bolsillo y recuperación sin empujar, tratamiento con botón de fatiga 72 a salud 100, partida sintética idéntica en bytes y recarga.
- Ayuntamiento: cuatro hojas originales, materiales, mallas y posiciones/colisiones iguales en cuatro fases de apertura; pruebas independientes V38 de 629/1140 verificaciones repetidas. La regresión de salud, rescate y ambulancia queda comprobada en el motor.
