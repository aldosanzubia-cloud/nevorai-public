# Evaluación de recursos para NÉVORAI · enero 2027

**Criterio:** conservar el estilo original (mezcla propia de tecnología, magia y civilizaciones evolutivas), Godot 4.8 Compatibility y Android de gama media. Ni nuevas dependencias ni compras sin una mejora comprobable. La licencia de un repositorio no cubre necesariamente modelos, texturas o sonidos ajenos incluidos. Verificar el archivo concreto y su procedencia antes de publicarlo. Las referencias de técnicas no autorizan copiar el diseño de otros videojuegos.

| Recurso | Decisión y posible aporte |
|---|---|
| [TRELLIS.2](https://github.com/microsoft/TRELLIS.2) | Evaluar más adelante: MIT, generación de modelos; GPU NVIDIA de 24 GB no disponible. No es dependencia del juego. |
| [Hunyuan3D 2.1](https://github.com/Tencent-Hunyuan/Hunyuan3D-2.1) | No integrar: licencia con restricciones geográficas; requisitos GPU. |
| [ComfyUI-3D-Pack](https://github.com/MrForExample/ComfyUI-3D-Pack) | Diferir: nodos MIT, modelos con licencias distintas y requisitos GPU. |
| [Meshy](https://www.meshy.ai/es/free-3d-models) | Evaluar cada recurso, verificar autoría y atribución. Comunidad CC0 según [condiciones](https://help.meshy.ai/en/articles/10225410-what-are-the-community-guidelines-for-meshy); [plan gratuito](https://help.meshy.ai/en/articles/15696428-what-is-included-on-the-free-plan) no implica que todos los modelos sean CC0. |
| [Krea](https://www.krea.ai/es/apps/ai-3d-model-generator) | Diferir: servicio externo; restricciones del plan gratuito, ningún envío de arte privado. |
| [TurboSquid](https://www.turbosquid.com/licensing) | No incorporar modelos crudos a repositorio público por restricciones de redistribución. |
| [Android 3D Engine](https://github.com/the3deer/android-3D-engine) | No: duplicaría el motor y la arquitectura. |
| [GDevelop](https://github.com/4ian/GDevelop) | No migrar: arquitectura distinta; mantener el juego nativo existente. |
| [CC0Tree](https://github.com/SkywolfGameStudios/CC0Tree) | Evaluar árboles concretos CC0; medir geometría, hojas y LOD. |
| [Quaternius](https://quaternius.com/) | Seleccionar módulos gratuitos CC0 de arquitectura/interiores, adaptarlos a identidad y presupuestos del proyecto. |
| [Kenney](https://kenney.nl/assets) | Seleccionar recursos CC0 ligeros, no reemplazar modelos principales propios. |
| [Poly Haven](https://polyhaven.com/) | Adoptar mapas CC0 seleccionados; ya hay texturas usadas. |
| [Godot](https://github.com/godotengine/godot) | Motor existente, MIT. |
| [Godot 4.8](https://godotengine.org/releases/4.8/) | Mantener versión y Compatibility actuales; no migrar por sumar funciones. |
| [Blender](https://www.blender.org/) | Autoría de modelos, UV, rig, LOD, comparaciones técnicas offline. |
| [GodotFPS-Template](https://github.com/bukkbeek/GodotFPS-Template) | Referencia MIT de controles; no sustituir la tercera persona ni importar arte sin revisar. |
| [Demos oficiales Godot](https://github.com/godotengine/godot-demo-projects) | Referencia MIT; navegación, partículas, interacción táctil y LOD; evaluar versión compatible. |
| [Godot-Templates](https://github.com/Godot-Templates) | Referencias de mecánicas, inventario, construcción; no copiar mundos o música. |
| [Godot Ship Kit](https://github.com/vladosskins178/godot-ship-kit) | Referencia de pruebas visuales reproducibles; no dependencia. |
| [ambientCG](https://ambientcg.com/) | **Aplicado V49:** PaintedMetal005 CC0 transformado en atlas de color neutro, normales y rugosidad para la pintura original. [Licencia](https://docs.ambientcg.com/license/). |
| [Poly Haven Textures](https://polyhaven.com/textures) | CC0; seleccionar mapas existentes y compresión, sin descarga masiva. |
| [EmergenTexture](https://huggingface.co/datasets/FlyingFrog/EmergenTexture) | Evaluar materiales concretos CC0 para biomas; no descargar el dataset completo. |
| [normalmap.ai](https://normalmap.ai) | Opcional; preferir generación offline reproducible con Blender y herramientas propias. |
| [VFX Sketchbook](https://github.com/gtibo/VFX-sketchbook-Godot-4.x) | Ideas de efectos; Forward+ y recursos externos requieren adaptación y auditoría. |
| [GDQuest VFX](https://github.com/gdquest-demos/godot-4-VFX-assets) | Código MIT; no reutilizar arte con licencia no comercial ni VFX Forward+ sin adaptación. |
| [Godot VFX Library](https://github.com/haowg/GODOT-VFX-LIBRARY) | MIT, sobre todo 2D; ideas para HUD y señales, no instalar biblioteca completa. |
| [Godot Shaders](https://godotshaders.com/) | Licencia por shader ([FAQ](https://godotshaders.com/faq/)); analizar viento y agua sin dependencias de captura de pantalla pesada. |
| [Godot Sound Manager](https://github.com/nathanhoad/godot_sound_manager) | MIT; ideas de mezcla, buses, fundidos y límites, aprovechar audio propio. |
| [Easy SFX Manager](https://github.com/ndcrd/easy_sfx_manager) | MIT; referencia espacial; no sustituir el sistema existente. |
| [Freesound](https://freesound.org/) | Revisar licencia de cada efecto; preferir CC0. No descargar música protegida ni añadir cuenta innecesaria. |
| [Sonniss Game Audio GDC](https://sonniss.com/gameaudiogdc) | No incorporar al repositorio público: [licencia de juego terminado](https://sonniss.com/gdc-bundle-license/) no permite redistribución de archivos crudos/modificados por separado. |
| [AudioCraft](https://github.com/facebookresearch/audiocraft) | No instalar: licencia de pesos no comercial y GPU no disponible. |
| [Stable Audio Tools](https://github.com/Stability-AI/stable-audio-tools) | MIT código; revisar por separado licencia de pesos/modelos, requisitos GPU; sin integrar. |

## Implementación y siguiente evaluación

V49 usa material CC0 transformado (ver [procedencia](provenance/ambientcg-rover-v49.json)) y efectos mecánicos no musicales creados por el proyecto. Mantiene la forma y las rutas del vehículo. Para próximas etapas, evaluar un solo recurso ligero a la vez: arquitectura original diferenciada, follaje, animación, clima o audio. Comparar escenas con idéntico ángulo y calidad; medir FPS/p95 en un Android real cuando esté disponible, no inferir FPS de pruebas headless.
