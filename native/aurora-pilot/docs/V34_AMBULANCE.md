# V34: ambulancia de apoyo de Aurora

El teléfono interno del juego solicita el servicio ya existente de Nara. Una ambulancia original sale de su base, se desplaza por una vía de acceso independiente hacia los dos puntos médicos (Clínica y Paseo Sur) y regresa. Ofrece apoyo visual y sonoro; no representa todavía transporte de pasajeros ni Nara viajando dentro. Nara conserva la única autoridad para despachar y tratar, con proximidad, suelo, línea de visión, necesidad de atención y aceptación explícita. La llegada del vehículo nunca cura, premia ni debita.

- Vehículo de 1,110 triángulos y 9 superficies, ruedas que giran en las dos direcciones, balizas alternadas emisivas sin luces dinámicas; sin texturas nuevas.
- La caja física 1.22 × 1.60 × 2.64 m usa consultas de forma y barrido, excluye su propio RID, frena ante obstáculo. El giro en base comprueba envolvente cilíndrica conservadora. Si se bloquea 12 segundos durante salida, cancela su apoyo y vuelve cuando sea posible. Si Nara acepta una nueva llamada mientras el vehículo vuelve, solo inicia nuevo apoyo al volver y mientras esa llamada siga activa.
- Sin otro tratamiento, cambio de guardado, permisos ni llamada real. El estado del vehículo es de sesión. El teléfono indica su estado sin alterar acciones.
- Sirena espacial no musical original de 1.2 s, 52,920 bytes PCM mono generados localmente; una voz adicional limitada, solo con movimiento y servicio activo, obedece Silencio/Suave/Normal y suspensión/foco. La intención de audio está verificada headless, no su reproducción en teléfono.
- Límite visual: ruedas y cuerpo permanecen horizontales con apoyo conservador en el terreno. Una estimación de alineación en la ruta muestra hasta 9.9 cm de separación en la rueda más alta sobre el terreno irregular. No es una captura del dispositivo; futura mejora de articulación de suspensión.

Pruebas:
- 69 suites de fuente en conjunto (66 existentes, 3 nuevas).
- Prueba de servicio independiente 15,201 comprobaciones a 30 Hz y 26,296 a 60 Hz de física fija (41,497 total). 5,841 barridos de geometría y otras 5,841 muestras de solapamiento. Verifica ambos destinos, doble solicitud, bloqueos temporales, salida abortada, regreso bloqueado y nueva solicitud encolada, ausencia de tratamiento sin proximidad/LOS, consentimiento una vez, guardado y reinicio exactos. Se usan fixtures sintéticos y controles táctiles en el juego real headless, no dispositivo físico.
- 4,507 comprobaciones del modelo y 17 del audio local por frecuencia. V33 y V32 conservadas; medición seleccionada de escena 54,010 triángulos/233 superficies, no trabajo de GPU medido.
- Sin APK nuevo firmado ni medición FPS, p95 o temperatura de un Android físico.
