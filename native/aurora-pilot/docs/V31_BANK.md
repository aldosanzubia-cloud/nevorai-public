# V31 · Banco de Aurora

Primer módulo bancario, integrado del PR #11 de Antigravity con correcciones de revisión. Mateo Vidal atiende desde una ventanilla de acceso físico por la avenida. El jugador puede consultar, depositar y retirar Vélix ficticios, sin préstamos, intereses o dinero real. La operación requiere monto válido, confirmación en dos pasos, proximidad y línea de visión física, y revisión vigente. Conserva la suma cartera + cuenta, protege contra duplicados y rechaza guardados fallidos; esquema 12 se activa al confirmar una operación válida y conserva cargas anteriores.

Correcciones: acceso por el lado de clientes, altura y rayos reales contra paredes, confirmación inválida si cambia la revisión o saldo, validación de recibos y secuencia, ajuste de textos y controles en resoluciones pequeñas, rampa visual ajustada a la colisión existente. El modelo de Mateo es provisional. La cubierta es visual y física; la protección del clima y adaptación de cámara interior quedan pendientes. Se mantienen el resto de rutas, terreno, estado, modelos y V30.

Geometría añadida: 384 triángulos/5 superficies, reutiliza texturas. Las pruebas headless de 30/60 son pasos de simulación, no FPS físicos. Ejecutar tests/bank_smoke.gd, tests/bank_review_smoke.gd y el runner general tras importar el proyecto.
