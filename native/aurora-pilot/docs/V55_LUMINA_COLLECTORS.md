# V55 · Firma visual de Lúmina

El Observatorio de Lúmina ahora se reconoce desde el camino norte: dos receptores atmosféricos de forma mineral facetada enmarcan su anterior aro de observación, conservando la pareja en torno a un núcleo propia de Aurora. Sus soportes de cobre se asientan en la cubierta inclinada, las caras de piedra mineral y los paneles de color verde azulado sugieren un instrumento cívico pasivo. No es un arma ni un sistema meteorológico nuevo: las lecturas del panel interior siguen siendo las mismas del clima y del meteorito; Cira continúa su rutina habitual.

La nueva geometría consiste únicamente en las dos carcasas cerradas (20 triángulos por carcasa), un apoyo de cobre (12 por apoyo) y cinco esquinas de panel opaco (3 triángulos por panel), para un total de **70 triángulos añadidos** al lote existente. El conjunto permanece dentro de la proyección horizontal del techo, con cuadro local x=13.855–14.405, y=3.27–4.43, z=17.08–20.52, y un espacio de al menos 0.22 m entre cada apoyo y la parte exterior del aro original. No agrega texturas, materiales, luces, cuerpos, colisiones, superficies, dependencias ni trabajo por frame.

- Observatorio V54: 1,168 triángulos / 3 superficies / 11 formas de colisión.
- Observatorio V55: 1,238 triángulos / 3 superficies / 11 formas de colisión.
- Los 2,970 vértices originales de CivicInstrument se conservan, incluidas todas sus coordenadas, normales, UV, tangentes y colores. Los 210 nuevos vértices son exclusivamente del techo.
- Las 11 formas físicas, el suelo, las rampas, el rótulo, la consola, la entrada y la ubicación de Lúmina permanecen intactos.

## Cómo probar

1. Camina hacia Lúmina (al norte, coordenadas aproximadas x=11.2, z=0.2); desde el camino, mira al techo y distingue las dos aletas que enmarcan el aro de cobre.
2. Entra por la misma rampa, visita el panel, habla con Cira y sal por el acceso; los controles y la interacción son los anteriores.
3. Comprueba los tres perfiles gráficos. El presupuesto geométrico es el mismo para la decoración en los tres, sin luces ni animaciones extra; los antiguos niveles de detalle se mantienen.
4. Ejecuta godot --headless --path . --fixed-fps 60 --script tests/observatory_collectors_smoke.gd para analizar los vértices reales, sus colores y normales, el apareamiento geométrico, 18 rayos sobre los apoyos y la identidad de las colisiones. Las pruebas V51/V52 conservan las comprobaciones antiguas y únicamente contabilizan los nuevos 70 triángulos. El renderer headless no mide GPU ni FPS de Android.
