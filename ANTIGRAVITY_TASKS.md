# NÉVORAI — tarea vigente de Antigravity

Actualizado: 1 de enero de 2027 (hora local de Chihuahua).
Repositorio: https://github.com/aldosanzubia-cloud/nevorai-public

## ACTIVA — AG-050-OPT: optimización visual de Velo Gris

- **Rama de trabajo:** `antigravity/velo-gris-optimizacion-v68`.
- **Base:** revisión aprobada del PR #50, `377a4ade3c40653e51fc48167b96eb780385ab3b`.
- **Estado:** lista para trabajar en rama separada. El integrador está verificando V67 (rover) y preparará V68 (integración visual del PR #50). No modifiques ni fusiones el PR #50.

**Objetivo:** reducir el coste de animación y apoyo al suelo de Kael, Vesper y Elian sin perder el arte de la revisión aprobada. La medición independiente de escritorio, descontando el arranque, fue aproximadamente 3.12 ms por paso conjunto de tres rigs. No es una medición de teléfono.

### Trabajo autorizado

1. Optimizar consultas del pavimento por área XZ, caché y eliminación de cálculos redundantes. La solución debe conservar el apoyo real y las señales de combate; no omitir verificaciones para ganar velocidad.
2. Mantener las siluetas, armaduras, materiales, LOD y poses del PR #50. Prueba el apoyo sobre el pavimento visible en movimiento y transiciones a 30/60 Hz en cada LOD: máximo 4 mm de penetración, medido mediante posiciones de vértices deformados y rayos a la malla visible.
3. Comparar CPU antes/después con la misma prueba, descontando inicialización y separando animación, consultas al suelo y efectos. Documentar métricas de escritorio y, solo si realmente se miden, del Android físico.
4. Conservar las advertencias de Kael (0.55 s) y Vesper (0.65 s), colisiones, controles, poderes, HUD, guardados, economía, efectos y presupuesto completo incluyendo jugador. No ampliar límites para ocultar una regresión.
5. Crea un PR independiente con pruebas y resultados. Si no hay mejora significativa sin degradar el apoyo, informa y conserva el código anterior.

### Entrega y aceptación

- Pruebas de arena, contacto con suelo, presupuesto visible activo/teórico, victoria/derrota y regreso a Aurora; regresión relevante a 30/60 Hz en Godot Compatibility.
- Sin reescribir el motor, sin editar Vivero del Alba, Circuito Astral, Sena, rover ni guardado; sin nuevas dependencias, permisos, servicios o APK.
- Indica el commit de partida, archivos modificados, resultados reproducibles y limitaciones. Abre un PR sin fusionar `main`; espera revisión del integrador.

## Completada (revisión, integración pendiente)

- AG-050-ARTE: PR #50 revisión `377a4ad`, arte y rig de Velo Gris aprobado para integración selectiva. Verificado de forma independiente en escritorio; rendimiento real en Android pendiente.

## Próximas tareas

Se publicarán aquí cuando estén listas. Consulta siempre la versión de `origin/main` antes de iniciar otra tarea.
