# Corrección del rover al regresar de la arena

Al volver de la arena opcional, el explorador y el rover siguen siendo las
mismas instancias. Godot invalida el estado de contacto con el suelo de un
`CharacterBody3D` cuando vuelve a entrar al árbol. El rover estacionado ya
había terminado su asentamiento inicial, por lo que no volvía a calcular ese
contacto y `Subir al rover` dejaba de estar disponible aun a distancia válida.

La corrección es local al controlador del rover: cuando vuelve a entrar al
árbol, si estaba estacionado y había terminado el asentamiento inicial, se
programa una ventana física máxima de 0.25 s para recuperar el apoyo existente
mediante `apply_floor_snap()`. Esta llamada usa las colisiones de Godot, no
asigna una posición ni fuerza un estado. Se detiene al recuperar el apoyo o
agotar el plazo. Se ejecuta en el paso físico normal del rover después de
desbloquear los controles; no continúa mientras Aurora está apartada en la
arena. No cambia la rotación, el contador de distancia/impactos, las colisiones,
los datos guardados, la economía ni la validación de distancia, altura,
velocidad y línea de visión al subir/bajar.

## Cómo probar

1. Entrar a la arena opcional y volver a Aurora.
2. Caminar hasta el rover del distrito oriental y subir con el botón
   habitual, conducir, frenar y bajar.
3. Volver a entrar y salir de la arena y regresar al rover, que debe conservar
   la nueva ubicación en vez de aparecer en el estacionamiento original.
4. Desde el rover estacionado, saltar: no debe ofrecer subir mientras el
   personaje está en el aire.
5. El rover sigue requiriendo contacto físico válido y un acceso sin
   obstrucciones.

`tests/rover_arena_return_smoke.gd` utiliza controles táctiles de la interfaz
real, dos retornos y un desplazamiento efectivo del rover antes del segundo
retorno. Verifica la misma instancia y su arte, la continuidad de posición
y giro, la recuperación física, el acceso en tierra, el bloqueo durante un
salto y frente a una pared física temporal, la conducción y el descenso, y
la partida/respaldos sin cambios. Se prueba a 30/60 Hz de simulación, no es
una medición de FPS de un teléfono Android.
