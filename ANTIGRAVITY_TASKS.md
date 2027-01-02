# NÉVORAI — tarea vigente de Antigravity

Actualizado: 1 de enero de 2027, hora local de Chihuahua.
Repositorio: https://github.com/aldosanzubia-cloud/nevorai-public

## ACTIVA — AG-060-VERDE: vegetación de Aurora con siluetas naturales

- **Base exacta:** main público V71 `09fa1bd57c1b1af3d904093ee64393c1aa25fcf3` (o nueva main verificada si ya cambió antes de iniciar).
- **Rama nueva:** `antigravity/aurora-vegetacion-v73`, abre un PR contra main. No mezcles con PR #50 o #56, ni edites sus ramas.
- **Objetivo de Aldo:** aumentar el realismo visual conservando fluidez en Android, identidad original y todas las funciones previas.
- **Alcance:** mejora las siluetas y variedad de la vegetación del horizonte de Aurora. Trabaja en la vegetación, no en el suelo, clima, personaje, tráfico, nuevos habitantes/animales o edificios; el integrador desarrolla esas áreas por separado. Usa exclusivamente recursos originales o los ya autorizados del proyecto con atribuciones intactas.

### Resultados esperados

1. Identifica el conjunto real de árboles/siluetas de contexto y paisaje del horizonte. Compara la vista actual desde cámara de juego, con y sin niebla. Selecciona una franja de paisaje y conserva todos los puntos de apoyo y accesos.
2. Produce variedad perceptible de tronco, copa, ramas y color, con mayor naturalidad que las siluetas repetidas. Reutiliza mallas/materiales compartidos, instancias o lotes existentes; evita añadir una luz o sombra por planta. Diferencia las formas con intención artística y sin copiar activos de otros juegos.
3. Adaptación por perfil y distancia: Ahorro conserva como máximo la complejidad anterior; Equilibrado/Alto muestran mayor detalle cercano. Sin árboles flotantes, hojas aisladas ni plantas sobre caminos. Mantén las 240 raíces de pasto, los caminos, la fauna, rutas civiles y edificios originales. No cambies terreno físico, terreno macro, meteorito, guardados, economía, clima, HUD, controles o cámara.
4. Presupuesto incremental objetivo: no más de 1,500 triángulos visibles en detalle cercano y 3 lotes/superficies opacas nuevos (idealmente reutiliza existentes). Sin materiales/recursos externos de pago, nuevas dependencias, permisos o llamadas. Si el método necesita un alpha costoso, mide el recorte/overdraw donde sea posible y conserva fallback ligero.
5. Prueba fase clara y tormenta, los tres perfiles, transición LOD sin salto excesivo, y el recorrido táctil real a 30/60 Hz. Comprueba apoyo contra el terreno y ausencia de cruces con las rutas originales, en particular estación, Oren, Maia, vivero, comisaría y fauna.

### Entrega y criterios

- En el PR: archivos exactos, comparación técnica de misma cámara/posición/estación, triángulos/superficies/materiales/texturas antes y después, pruebas y límites. No presentes una reconstrucción como captura real ni CPU de escritorio como FPS Android.
- Conserva Godot 4.8 Compatibility, perfiles, importación Android y export sin nuevas dependencias. No publiques APK, no cambies firma ni main, no incluyas datos reales. No amplíes mapa ni alteres mecánicas. Espera revisión independiente.
- Si el cambio es apenas visible, no lo infles con geometría: mejora composición o devuelve una propuesta concreta y medible.

## Estado de colaboraciones

- AG-050-ARTE: PR #50 revisión `377a4ad` integrada selectivamente en V68. No fusionar PR #50 directamente.
- AG-050-OPT: [PR #56](https://github.com/aldosanzubia-cloud/nevorai-public/pull/56) revisión `aa254541b831429b33210dfab0e22104756917ee`. Revisión independiente **aprobada para plaza horizontal fija / contrato actual**. 960 casos del bloqueo previo sin diferencias de caché; microdesplazamiento anterior queda con separación +0.999933 mm. 228,252 consultas densas sin diferencia >0.1mm; 146,900 transformadas sin discrepancia; 10,179 comprobaciones de jugabilidad, colores terminales correctos, rutas originales y pies sin nueva penetración. Coste de CPU en escritorio del recorrido de bordes disminuyó aproximadamente 90% (no FPS Android). Una limitación diagnóstica fuera del comportamiento actual: cambiar la transformación de la plaza después de guardar la caché puede conservar el soporte anterior; el integrador evalúa una guardia local mínima antes de integrar. No amplíes el alcance de PR56 ni modifiques ahora la rama. No se ha fusionado aún.
- V71 pública y verificada; V72 explorador/terreno en pruebas por el integrador. El transporte, habitantes/edificios y nuevas criaturas siguen en tareas independientes. No dupliques su trabajo.

Consulta siempre la tarea de `origin/main` antes de iniciar otro encargo.
