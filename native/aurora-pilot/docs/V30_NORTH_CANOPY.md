# V30 · Copa natural del árbol norte

Se sustituye exclusivamente el follaje de seis tarjetas antiguas por doce ramas finas y veinticuatro grupos de hojas de cerca. El detalle a distancia usa doce grupos; el tronco, raíces, jardineras, terreno y colisiones se conservan. La selección visual usa distancia horizontal a cámara/jugador, por perfil gráfico y con histéresis, sin cambio del estado de juego. Se reutiliza la textura de hojas existente con alpha scissor.

Geometría: 192 triángulos de ramas y 96 de follaje cercano (48 lejos). El área geométrica de tarjetas pasa de 22.8872 m² a 20.7061 m² cerca y 10.8842 m² a distancia. No es una medición de tiempo de GPU, sobrecarga real ni FPS.

Prueba reproducible: importar el proyecto y ejecutar tests/north_canopy_smoke.gd y el runner general. El test usa casos sintéticos.
