# V46 — Siluetas y uniforme de los personajes cívicos

Objetivo: reducir las proporciones excesivamente juveniles de Iria Ríos,
Elena Solís y Mateo Vidal sin sustituir el rig compartido de 53 articulaciones
ni añadir recursos costosos para Android Compatibility.

## Cambio

- Se ajustan posiciones existentes en el espacio de reposo: la suela conserva
  exactamente su altura; los zapatos reducen un 18% su anchura y un 16% su
  longitud. El hombro de la chaqueta aumenta hasta 2,75 cm hacia afuera por lado.
- El cuello se conserva en los vértices originales. La cabeza es 3,2–3,4%
  más estrecha en su dimensión máxima y 10,3–12,5% más corta en altura frente
  a V45, con reducción adicional del ancho en la región craneal superior.
- Las deformaciones se atenúan antes de alcanzar las zonas no afectadas.
  Las normales se recalculan con la inversa transpuesta del jacobiano local.
  Se conservan topología, pesos, índices LOD, normales fuera de la región
  modificada, transformaciones de huesos y animaciones del GLB.
- Se corrigen los restos de tela tostada y se delimitan hombros, cuello,
  costura central y distintivo mediante colores de los vértices existentes.
  La insignia de Iria tiene un gradiente compacto. Sin UV nuevas, texturas,
  geometría adicional, luces ni sombras dinámicas.

## Verificación y límites

La prueba tests/civic_tailoring_smoke.gd compara los flujos geométricos de las
tres instancias reales en main.tscn: 47.858 comprobaciones. Los presupuestos por
actor permanecen en 10.554 / 5.670 / 2.834 / 1.360 triángulos, 2 superficies
en todos los niveles. tests/civic_humanoid_smoke.gd verifica la geometría,
normales, índices, huesos, animación y materiales, con 470.562 comprobaciones
de los dos modelos cívicos anteriores. El recorrido de la comisaría conserva
11.504 comprobaciones a 60 Hz y los 134 m de desplazamiento táctil.

La prueba independiente comprueba también poses esqueletales: diferencia
máxima de altura mínima del pie de 2,217 cm en las poses muestreadas, con
altura de suela idéntica en reposo. No se presenta esa aproximación como
medición de contacto visual en un teléfono. No se han medido FPS, temperatura,
batería ni rendimiento gráfico de Android físico. Se mantiene la geometría
estilizada de los modelos originales, no un aspecto fotorrealista AAA.
