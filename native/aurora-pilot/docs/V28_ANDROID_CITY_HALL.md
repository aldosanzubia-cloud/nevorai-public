# Aurora V28 — Primer puesto municipal del Ayuntamiento

Integración revisada del [PR #8 de Antigravity](https://github.com/aldosanzubia-cloud/nevorai-public/pull/8), revisión 6247330b259a78c397525d543b00487b37f44639. El Ayuntamiento comienza como un **puesto exterior** accesible al llegar físicamente. Elena Solís, delegada ficticia, tiene una rutina local, diálogo y cambia su tarea durante la lluvia. Su aspecto es un modelo provisional low-poly; no es una nueva ciudad, edificio transitable ni refugio.

El informe del puesto muestra el estado de la simulación local, incluidos saldo del jugador (Vélix ficticios), stock, obra municipal, otras obras, salud y servicios. No es un censo ni tesorería real. Banco, seguridad, bomberos, educación, protección civil y puerto espacial están registrados como planes, no servicios activos.

La reparación del taller puede solicitarse voluntariamente por 0 Vélix en el puesto y usa el mismo libro finito de tres unidades municipales y el trabajo existente de Oren/Maia. No concede pagos, recompensas ni recursos extra; la solicitud alternativa no duplica una obra ya activa. El guardado schema11 es optativo a partir de la nueva solicitud, mantiene los registros y créditos anteriores y no actualiza las partidas por el mero hecho de abrirlas.

## Correcciones de integración

- Se ajustan cinco cajas físicas a los volúmenes visibles de la mesa y se reduce el plinto para despejar la ruta de Elena. La base se integra al terreno y el rótulo queda adherido al tablero. El modelo provisional de Elena conserva su cápsula. No se cambia el terreno, horizonte ni otros edificios.
- Se reemplaza el informe que se solapaba con botones por páginas de estado con navegación y pie fijo, medición de texto real, sin perder la información de las necesidades ni confundir las promesas futuras con instituciones existentes.
- La solicitud exige panel abierto y proximidad física; se revocan las pulsaciones viejas al navegar, redimensionar o cerrar el panel. Un índice táctil duplicado no puede cambiar de botón durante una pulsación y arrastrar fuera cancela la acción.

## Evidencia y límites

+240 triángulos en cuatro superficies, cinco colisiones de mesa y una cápsula de Elena; sin nuevas texturas, luces, sombras proyectadas o permisos. Se comprobaron 2,423 condiciones de geometría, 441 rayos de soporte, trayectoria física de la delegada y ruta sintética de joystick de 19.66 m. Se verificaron 1,287 condiciones independientes del sistema de estado, incluidos 37 guardados sintéticos anteriores conservados, solicitudes inválidas/duplicadas, fallos de almacenamiento y orden de operaciones. La interfaz corregida pasó 37,190 comprobaciones independientes a cadencias fijas 30 y 60 sobre 6 regiones lógicas, estados reales de la simulación, ocho páginas y entrada táctil. El proyecto Android sigue horizontal; las pruebas verticales son fixtures lógicos.

60/60 regresiones de fuente privada equivalente y 60/60 en la copia pública limpia. 59/59 ejercicios independientes de fuente (seis procesos interrumpidos por recursos se repitieron individualmente y aprobaron) y 59/59 del paquete APK exacto. La reparación física completa instaló las 3 unidades con Oren y Maia, sin costo ni XP adicional, y el estado se recuperó exactamente al recargar. No hay medición en teléfono de FPS, GPU, temperatura, legibilidad o gestos del sistema. El preset permanece sin firma para la copia pública. No hay servicios reales ni dinero real.
