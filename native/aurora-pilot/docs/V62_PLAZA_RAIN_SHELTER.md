# V62 · Los habitantes buscan refugio

El paseo sur tiene dos refugios gemelos de Aurora: cubierta facetada verde, costuras de cobre, apoyos laterales y pequeñas placas de pavimento escaneado sobre el terreno existente. Ambos son abiertos y transitables; las 16 formas físicas incluyen 8 paneles convexos de techo, 4 columnas y 4 bases. Las dos estaciones originales de Nemi e Ivo quedan bajo techos sólidos. No cambian sus rutas de paseo, encuentros, estado guardado ni economía.

## Cómo comprobarlo
- Camina hasta la plaza sur en clima despejado. Nemi e Ivo pasean y se reúnen como antes.
- Cuando llueve, interrumpen su encuentro y recorren físicamente la ruta hacia sus refugios respectivos. Si ocupas uno, el habitante cede el paso; al liberarse vuelve al lugar.
- Bajo el techo, su diálogo confirma la protección. El explorador también puede entrar, salir y notar el cambio de lluvia y audio. El sistema excluye los lugares fuera de cubierta o sobre el techo. Cuando cesa la lluvia, ambos retoman su rutina.

Se usan dos superficies de malla para 912 triángulos adicionales y los materiales de concreto escaneado que ya existían. No se añaden texturas nuevas, luces dinámicas, servicios, permisos ni estado de partida.

## Pruebas reproducibles
`godot --headless --editor --path . --import --quit` y `python3 tests/run_smokes.py`. Prueba independiente: `godot --headless --path . --script tests/v62_shelter_independent.gd -- 30` (o 60). El caso V58 conserva sus rutas originales y ahora exige que ambos realmente queden bajo cubierta. Se prueban rayos de techo, postes, separación entre personas, rutas y guardados sintéticos. Los resultados son de simulación de escritorio, no FPS o captura de teléfono.
