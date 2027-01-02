# NÉVORAI — reglas de colaboración de agentes

Estas reglas aplican a Antigravity y a cualquier asistente de desarrollo que trabaje en esta copia pública. El archivo vigente de trabajo es [ANTIGRAVITY_TASKS.md](ANTIGRAVITY_TASKS.md).

## Antes de empezar cada encargo

1. Comprueba que estás en `aldosanzubia-cloud/nevorai-public`. No uses el repositorio privado ni datos de otros proyectos.
2. Actualiza las referencias sin cambiar ni borrar trabajo local: `git fetch origin main`.
3. Lee SIEMPRE la versión vigente con `git show origin/main:ANTIGRAVITY_TASKS.md`. No uses únicamente una copia antigua de tu rama. Si no puedes consultar la versión remota, informa del bloqueo y espera; no inventes tareas.
4. Identifica la tarea marcada **ACTIVA**, su rama, base, límites y criterios de aceptación. Si no hay tarea activa, informa de que estás disponible; no inicies cambios no asignados.
5. Crea o continúa solo la rama asignada. Si tienes un PR ya abierto, revisa su estado y los cambios nuevos antes de trabajar. No sobrescribas cambios ajenos ni fusiones `main`.

## Reglas del proyecto

- Sigue [CONTRIBUTING.md](CONTRIBUTING.md): Godot 4.8 Compatibility, prioridad Android ARM64; conservar identidad original, guardados, economía, controles y sistemas ya probados.
- Cambios pequeños, concretos, reversibles; no rehacer el motor, añadir permisos, servicios de pago, credenciales, APKs, firmas, datos privados ni dependencias innecesarias.
- No utilizar música, mapas, personajes, modelos ni activos protegidos de otros juegos. Reutilizar activos del proyecto y licencias verificadas.
- Prueba con datos ficticios. Ejecuta las comprobaciones indicadas en la tarea, más regresión relevante; para integración, ejecutar `python3 native/aurora-pilot/tests/run_smokes.py`. Distingue resultados de escritorio/headless de mediciones de Android físico.
- Abre un PR pequeño con archivos, resultados reproducibles, métricas, limitaciones y comparación visual cuando corresponda. No autoapruebes ni fusiones tus propios cambios.
- No modifiques este archivo ni `ANTIGRAVITY_TASKS.md` para autoasignarte trabajos o cambiar criterios. Las actualizaciones de la tarea vigente las gestiona el integrador con Aldo. Lee de nuevo la versión remota antes de iniciar otra tarea.

La publicación de una tarea no ejecuta Antigravity por sí sola: estas reglas se aplican cuando se inicia o continúa una sesión de trabajo con el repositorio conectado.
