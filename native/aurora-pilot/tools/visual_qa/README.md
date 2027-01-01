# Captura reproducible local (solo herramienta de desarrollo)

`capture.gd` abre la escena principal real de NÉVORAI y coloca al avatar en
la calle de Aurora (x=2.7, z=18.2). Establece la cámara nativa, perfil Alto,
fase meteorológica 38 s (tormenta), lluvia/humedad al 100 %, reloj de
ondulaciones .55 s (si la versión lo incluye). No edita el proyecto ni los
archivos de la partida. La ruta de guardado es exclusivamente
`user://v47-visual-synthetic.save`; usar además directorios XDG desechables.

Requiere Godot 4.8 con una sesión gráfica X11 funcional y Mesa/OpenGL 3, o
equivalente compatible. En Linux, con las rutas absolutas de la copia del
proyecto y de este archivo, ejecutar:

```bash
PROJECT="/ruta/absoluta/copia-del-proyecto"
HARNESS="/ruta/absoluta/capture.gd"
OUT="/ruta/absoluta/captura-1600x720.png"
ISOLATED="$(mktemp -d)"
mkdir -p "$ISOLATED"/{home,data,cache,config}
export HOME="$ISOLATED/home" XDG_DATA_HOME="$ISOLATED/data"
export XDG_CACHE_HOME="$ISOLATED/cache" XDG_CONFIG_HOME="$ISOLATED/config"
# Si la copia no dispone de sus recursos importados de Godot:
godot --headless --editor --path "$PROJECT" --import
# Solo en una sesión X11 local existente y autorizada:
LIBGL_ALWAYS_SOFTWARE=1 godot --path "$PROJECT" \
  --display-driver x11 --rendering-method gl_compatibility \
  --rendering-driver opengl3 --audio-driver Dummy \
  --resolution 1600x720 --fixed-fps 60 \
  --script "$HARNESS" -- "$OUT" 38 .55
```

Para 2400×1080, sustituir `--resolution 1600x720` por
`--resolution 2400x1080` y usar otra ruta de archivo. Verificar tamaño de
imagen y rectángulo lógico de contenido que imprime Godot; puede existir
letterboxing por la configuración nativa de la escena. El parámetro
`--fixed-fps 60` fija el avance temporal, NO mide el rendimiento.

Para comprobar estado y cámara sin una pantalla gráfica, no generar PNG:
```bash
godot --headless --path "$PROJECT" --fixed-fps 60 \
  --script "$HARNESS" -- "$OUT" 38 .55 --dry-run
```

En esta computadora se verificó la ruta de prueba en V46 y V47: coincidieron
avatar, cámara, ángulo, fase, lluvia, humedad y perfil. La captura raster
no se pudo producir: faltaba Xvfb; Xorg dummy disponible localmente falló al
crear sockets Unix (EPERM), también con autorización de ejecución. No
instalamos paquetes ni eludimos la restricción. El modo no simulado
rechaza explícitamente un display headless. La evidencia Blender aparte
es visualización técnica de mallas y materiales, no una captura de Godot
o Android. No inferir FPS de celular de esta prueba, ni exportar scripts de
desarrollo a APK.
