# Preset visual de pasto V54 (solo desarrollo, no incluir APK)

La prueba se ejecuta en una copia limpia de V54. Coloca únicamente un avatar de partida sintética cerca del parche original 0 (centro x=-11, z=5); espera que aterrice y comprueba suelo y desplazamiento. Utiliza una **cámara fija de QA, no la cámara nativa de juego**; la posición y rotación son iguales en las tres secuencias. Comprueba la proyección y una línea de vista libre a las raíces seleccionadas. Oculta los HUD para mostrar el pasto de cerca. No edita mallas, shaders, materiales ni guardados personales.

Fija las fases meteorológicas reales 5 s (Despejado) y 38 s (Tormenta eléctrica, lluvia al 100 %). Detiene el reloj de clima y el proceso automático del pasto; restaura exactamente las transformaciones originales y reinicia su reloj independiente. Llama a `update_wind(1/60)` del juego real; las animaciones reciben un calentamiento idéntico de seis pasos y se exige que hayan enviado transformaciones y tengan el número de instancias animadas esperado antes de capturar. Controla 120 pasos consecutivos por secuencia (2 s a paso fijo de 60 Hz), con metadatos de actualización y escritura por frame, máximos de desplazamiento de puntas/raíces y encuadre. El modo de referencia `static_storm` **es V54 con pasto mantenido en reposo**, no una compilación V53. `clear_motion` y `storm_motion` usan viento propio del clima; no es un cuestionamiento de la iluminación de V53. El tiempo fijo **no mide FPS**. En ejecución real los PNG serán raster de Godot en la computadora gráfica que ejecute la prueba, no Android.

## Ejecución aislada

```bash
PROJECT="/ruta/absoluta/copia-v54"
SCRIPT="$PROJECT/tools/visual_qa/capture_grass_v54.gd"
OUT="/ruta/absoluta/captura-v54"
ISOLATED="$(mktemp -d)"
mkdir -p "$ISOLATED"/{home,data,cache,config}
export HOME="$ISOLATED/home" XDG_DATA_HOME="$ISOLATED/data"
export XDG_CACHE_HOME="$ISOLATED/cache" XDG_CONFIG_HOME="$ISOLATED/config"
godot --headless --editor --path "$PROJECT" --import --quit
# Comprobación de metadatos, sin imágenes. Modos 0/1/2 = Bajo/Equilibrado/Alto
godot --headless --fixed-fps 60 --path "$PROJECT" --script "$SCRIPT" -- "$OUT" --dry-run --mode=2
```

En un host con sesión gráfica X11 funcional y autorizada, o equivalente compatible (no usar headless dummy):

```bash
godot --path "$PROJECT" --display-driver x11 --rendering-method gl_compatibility \
 --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 --fixed-fps 60 \
 --script "$SCRIPT" -- "$OUT" --mode=2
```

Si hay FFmpeg instalado, convertir las secuencias PNG verdaderas a clips individuales. Esto no genera imagen si solo se ejecutó el modo de metadatos:

```bash
for case in static_storm clear_motion storm_motion; do
  ffmpeg -framerate 60 -i "$OUT/$case/%04d.png" -c:v libx264 -pix_fmt yuv420p "$OUT/$case.mp4"
done
```

## Resultado verificado (Godot 4.8 headless)

| Perfil | raíces dentro de la cámara / seleccionadas | actualizaciones por 2 s | escrituras por 2 s | punta máx despejado | punta máx tormenta |
|---|---:|---:|---:|---:|---:|
| Bajo | 12/12 | 20 | 240 | 1.325 cm | 18.067 cm |
| Equilibrado | 28/28 | 30 | 840 | 1.473 cm | 19.893 cm |
| Alto | 48/48 | 40 | 1920 | 1.474 cm | 19.874 cm |

Raíces sin desplazamiento (0 m), cámara fija idéntica entre secuencias, referencia estática cero actualizaciones/escrituras, clima correcto, fase de viento reiniciada en cada secuencia. El encuadre de QA se comprueba con proyección y rayos físicos, no con raster. No existe aquí una sesión gráfica funcional (DISPLAY ausente, Xvfb no disponible). No se ha intentado alterar restricciones de pantalla ni se han producido PNG ni vídeo. El script rechaza la ejecución sin `--dry-run` en el renderer Dummy, antes de publicar un archivo como raster. Afirmaciones de rendimiento/FPS Android requieren medición física posterior en el teléfono.
