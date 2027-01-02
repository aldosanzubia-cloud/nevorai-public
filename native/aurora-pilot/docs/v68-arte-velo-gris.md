# V68 — Arte de Velo Gris

La arena opcional conserva la invitación, entrada/salida, geometría de
colisión, controles, poderes, daño, resultados, tiempos de aviso y la
continuidad de Aurora. Se incorporan los modelos de Kael, Vesper y Elian
con armaduras y siluetas diferenciadas, poses articuladas, materiales
PBR reutilizados y detalle visual escalonado. Los apoyos se calculan
sobre las superficies visibles (incluido el medallón) mediante un
caché limitado de triángulos y vértices de soporte por LOD. Los avisos
llevan el mismo tiempo de anticipación: Kael 0.55 s, Vesper 0.65 s.

## Procedencia e integración

Selección revisada del PR 50 de Antigravity, revisión exacta
`377a4ade3c40653e51fc48167b96eb780385ab3b`, cuyo padre real es V65
`3807d7cfe2248a971a9165c1970fa9743a398759`. Se aplicaron exclusivamente
cuatro módulos de arena, dos identificadores UID y la prueba ampliada
`grey_veil_encounter_smoke.gd` sobre la base V67. No se fusionó la rama
externa ni se importaron sus capturas, documentación, manifiesto o
activos adicionales. Proceden de los modelos, materiales y texturas
existentes; sus licencias y créditos no cambian. El rover posarena,
Vivero del Alba y Circuito Astral conservan su implementación.

## Límites y evidencia

- La revisión independiente anterior reprodujo 9,869 comprobaciones
  táctiles y de continuidad. El relé respeta la colisión original; el
  máximo de penetración de pie observado en muestras de juego fue
  3.49 mm, dentro de la tolerancia de 4 mm; no equivale a un contacto
  perfecto universal.
- En las rutas medidas, el máximo activo observado fue 30,620
  triángulos, 38,244 vértices y 62 superficies de malla; a 60 Hz con
  mezcla de LOD, 27,912/38,211/61. El máximo teórico (todo el pool de
  efectos y halos visible, incluyendo al jugador) fue 31,844/39,261/83.
  Los rótulos se cuentan por separado; son recuentos de geometría,
  no llamadas de dibujo de GPU.
- El LOD de los cuerpos reduce índices, no sus vértices compartidos.
  No se afirma ahorro de memoria del cuerpo. No hay sombras o luces
  dinámicas adicionales.
- Una medición de proceso CPU de escritorio Linux, descontando
  arranque, situó el coste de animación/apoyos en ~3.12 ms por paso
  conjunto de los tres personajes; no se extrapola a FPS, consumo o
  temperatura de Android. Pendiente perfilado en dispositivo.
- `tests/v68_art_ground_independent.gd` reproduce la ruta táctil previa
  (inicio, rechazo, pausa, cancelación, victoria y retorno) y verifica
  con rayos independientes sobre la malla real las muestras indexadas
  de los pies y la separación positiva de los anillos de aviso. Audita
  la geometría visible de toda la escena, incluyendo jugador y
  efectos activos, sin modificar la lógica de combate.
