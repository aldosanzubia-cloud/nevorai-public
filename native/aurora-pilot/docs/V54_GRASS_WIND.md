# V54 · Pasto vivo con el clima de Aurora

Las cinco parcelas de hojas recortadas de Aurora conservan sus posiciones, colores, mallas, materiales, texturas comprimidas, distancias, densidad, colisiones (ninguna) y semilla originales. Ahora las tarjetas cercanas se inclinan de forma coherente: una brisa ligera en cielo despejado aumenta suavemente con la intensidad real de la lluvia; siguen la dirección horizontal que ya usa el emisor de lluvia. No se inventa viento meteorológico independiente ni se cambian los estados de clima.

La raíz y las aristas inferiores permanecen exactamente donde estaban, junto con los ejes horizontales del modelo; se inclina únicamente el eje Y de las instancias ya existentes. Una onda espacial periódica con un máximo de inclinación 0.54 produce ráfagas con diferencias entre matas. Las instancias alejadas vuelven a su transformación de reposo exacta, incluso al reducir calidad. Las cajas de descarte contienen sus vértices en todo el rango posible. No se añaden polígonos, pases, materiales, sombras, luces, audio, texturas, cuerpos físicos, permisos, datos persistentes ni dependencias.

## Presupuesto

Bajo / Equilibrado / Alto limitan la actualización a 10 / 15 / 20 Hz respectivamente, solo matas visibles en parcelas cercanas con los mismos máximos de 12 / 28 / 48 por parcela. A lo sumo una pasada por frame, sin saltos acumulados tras pausas; una caída de frame larga se limita a 150 ms de animación. Al perder foco, ir a segundo plano o pausar el árbol, no se realizan escrituras ni avanza la fase de viento. Los restos de una transición aplazada se restauran al reanudar. No se aumenta el recuento de llamadas de dibujo: conserva 5 MultiMesh, una malla de 4 triángulos, una superficie y el recorte alfa 0.42; no utiliza un shader personalizado.

La fase, las transformaciones y el contador de escrituras son exclusivamente presentación local. Conserva los guardados.

## Cómo probar

- Camina a la parcela al norte y oeste de la avenida (alrededor de x=-11, z=5) o a la franja verde frente a la clínica. Observa de cerca el pasto durante cielo despejado y espera la tormenta eléctrica del ciclo meteorológico. Las puntas deben moverse de forma más marcada, sin desplazar la base.
- Cambia calidad entre Bajo, Equilibrado y Alto: se conservan las densidades precedentes. Al alejarte la vegetación recupera el reposo.
- Cambia a otra aplicación y regresa: sin ráfaga acumulada ni salto de fase. Comprueba FPS reales en tu teléfono con el diagnóstico integrado.

La prueba headless (godot --headless --path . --fixed-fps 60 --script tests/grass_wind_smoke.gd) verifica determinismo de las transformaciones enviadas a la API, el límite de frecuencia y la geometría, anclaje y estado preservados. El renderer Dummy no almacena los buffers de instancias para leerlos; en un dispositivo gráfico el test también compara el readback. Resultado de referencia: máximo desplazamiento de la punta 0.0141 m con cielo despejado frente a 0.1988 m con tormenta; no es una medición real de FPS ni rasterización en Android.
