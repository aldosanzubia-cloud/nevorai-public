# Colaboración en NÉVORAI

Esta copia de colaboración contiene el piloto Android nativo de Godot 4.8. La edición web queda fuera por ahora, a la espera de una revisión separada de código y medios. Las integraciones se revisan antes de incorporarse al desarrollo principal.

## Flujo de trabajo

1. Crea tu propia rama desde la versión disponible, por ejemplo `antigravity/nombre-de-mejora` o `dot/nombre-de-mejora`. No hagas cambios directos a main.
2. Abre un pull request de alcance pequeño. Describe problema, cambios, pruebas, archivos y límites; no mezcles funcionalidades ajenas.
3. Ejecuta las pruebas de la guía [Aurora](native/aurora-pilot/README.md). Si cambias jugabilidad, verifica guardado y controles táctiles; si cambias gráficos, conserva la geometría física y compara el mismo encuadre y presupuesto.
4. Espera revisión independiente. No fusiones tus propios cambios. Las ideas grandes se proponen antes de programarlas.

## Restricciones

- Conservar la identidad, el sistema de guardado y la historia del juego; no eliminar funcionalidades ni introducir una migración de motor sin acuerdo.
- Priorizar Godot Compatibility y Android ARM64 de gama media. Meta: 30 FPS estables en teléfono real; como objetivo, 60 FPS en escritorio. No reportar FPS medidos cuando solo se ejecutó una prueba headless.
- No introducir gastos, dependencias innecesarias, permisos de red o nuevos permisos, recopilación de datos, claves, contraseñas, firmas, archivos privados ni partidas reales. Las pruebas deben usar datos sintéticos.
- No copiar mapas, personajes, música, modelos, texturas ni recursos protegidos de otros juegos. Usar material original o de licencia compatible con atribución y procedencia verificables; no cambiar licencias de terceros. Para propuestas visuales, usar referencias de principios de diseño, no importar sus activos.
- No publicar instaladores ni cambiar el paquete o firmar una versión de distribución en esta copia. No compartir material que no estés autorizado a aportar. La visibilidad del código no implica una licencia de reutilización general.

La guía no sustituye la revisión de cada cambio ni concede una licencia nueva para el proyecto.

## Instrucciones para agentes

Consulta [AGENTS.md](AGENTS.md) y la [tarea vigente de Antigravity](ANTIGRAVITY_TASKS.md). Lee la versión de main antes de empezar en tu rama.
