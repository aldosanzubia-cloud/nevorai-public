# V47 — Ondas de lluvia sobre los charcos de Aurora

Una mejora exclusivamente visual, basada en la lluvia visible y los seis
charcos existentes. No se duplican charcos, se alteran materias originales,
colisiones, audio, meteorito, iluminación, duración de clima o guardado.

Se añade un MultiMesh de máximo 18 instancias que reutilizan una malla de
48 triángulos y un material transparente sin sombras. Un solo búfer
preasignado de 288 float32 (1152 bytes) contiene los 18 registros de
transformación 3×4 y RGBA; se envía por cuadro únicamente si hay instancias
activas. Los registros de diagnóstico se reutilizan. No hay nodos o partículas
nuevos por impacto.

Cada onda aumenta su radio de 0,045 a 0,235 m, se disipa suavemente en 0,89–1,13 s
y cambia de punto dentro del centro sólido del charco. Comparte la inclinación
del plano original de asfalto y está a 19 mm del asfalto (11 mm por encima del
charco). El color, radio y opacidad se calculan localmente. La opacidad depende
de humedad, intensidad de lluvia, edad y distancia. El máximo por charco es
uno/dos/tres (Ahorro/Equilibrado/Alto), a distancia máxima 6/9/11 m. Máximos
teóricos de 288/576/864 triángulos instanciados y una superficie compartida.
Las ondas desaparecen al secarse, al entrar bajo techo, cuando la aplicación
pierde foco o se pausa; al reanudar, se utiliza el estado climático actual.

Prueba propia rain_ripples_smoke.gd: 7.665/7.721 comprobaciones a 30/60 Hz,
3,90/3,96 m de desplazamiento táctil físico (entrada y salida del mercado);
se comprueban los vértices transformados, las plumas de alfa, los perfiles,
la expansión temporal, los límites de las superficies, los avisos de pausa
y el retorno al clima seco. Las pruebas previas weather_smoke,
v15_weather_horizon_smoke, thunderstorm_smoke y texture_import_smoke mantienen
la geometría, la lluvia, el cielo, los materiales y el audio originales.

El renderer dummy de Godot en modo headless no devuelve el contenido del
búfer gráfico. Se valida el búfer explícito preparado que se entrega al
MultiMesh; una captura técnica de malla no equivale a una captura raster
del motor, ni a una medida de FPS, temperatura o batería de Android físico.
