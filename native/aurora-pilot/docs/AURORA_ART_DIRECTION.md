# NÉVORAI · dirección de arte de Aurora

Esta es una guía de diseño para futuras contribuciones, no una lista de funciones implementadas. Aurora debe ser reconocible como una ciudad del universo de NÉVORAI: una civilización que repara, transforma y recuerda su entorno. El lenguaje visual nace de su tecnología cívica y las fuerzas del Alba, no de reproducir personajes o ciudades de otros juegos.

## Lenguaje visual

- **Silueta:** formas construidas con facetas grandes, remates inclinados y dos elementos que enmarcan un núcleo. Los edificios públicos comparten ese motivo discretamente, pero cada uno responde a su oficio. No repetir módulos como cajas idénticas.
- **Material:** concreto mineral claro, piedra oscura, metal pintado desaturado y detalles de cobre envejecido cuando corresponda. Las normales sugieren un material real; el desgaste cuenta una historia, no debe dominar el color ni parecer mármol sobre metal.
- **Luz:** azul verdoso apagado para tecnología pública. Los elementos luminosos son pequeños y localizados. Contraste por forma, profundidad, luz ambiental y color, no por ventanas y letreros que emiten neón sin razón.
- **Vida:** objetos y señales tienen una función visible: refugio, reparación, información, cultivo o rescate. Los daños por desastre, cuando se implementen, cambian uso y estado, no solamente partículas.
- **Identidad de cada planeta:** no extrapolar automáticamente la arquitectura de Aurora a nuevos mundos. Diferenciar por ecosistema, materiales, escala, ocupaciones y comportamiento de habitantes; conservar solo iconos de accesibilidad y navegación de la interfaz.

## Reglas para implementar

1. Modelo jugable: primero delimitar recorridos, puerta, espacio de cámara y uso; después añadir detalles. No colocar mobiliario visual en rutas sin colisión adecuada ni extender mallas fuera del terreno.
2. Originalidad: los modelos, emblemas y nombres nuevos deben ser propios. Un recurso externo es materia prima, no el estilo final; registrar origen y licencia específica, sin copiar marcas, mapas, personajes, música o arquitectura de otros juegos.
3. Godot 4.8 Compatibility: compartir materiales, atlas y texturas comprimidas; geometría lejana simplificada. Sin depender de SSAO, decals, niebla volumétrica ni luces dinámicas innecesarias.
4. Android: medir en el mismo ángulo, condiciones meteorológicas y perfil; mostrar captura técnica como técnica. Nunca identificar pruebas headless como FPS de celular. Objetivo 30 FPS estables en equipo de gama media.
5. Economía y guardado: no alterar archivos existentes por cambios cosméticos; usar pruebas reproducibles, rutas táctiles reales del motor, comprobación de colisiones y migración. No publicar credenciales ni instaladores en el repositorio público.

## Criterio de aceptación de la siguiente arquitectura

¿Se reconoce de lejos? ¿Desde dónde entra la persona? ¿Tiene una función en el mundo? ¿Parece perteneciente a Aurora sin depender de un cartel? ¿Sigue funcionando en calidad baja? ¿Se mantiene el recorrido anterior? Si la respuesta no es verificable, preparar un prototipo aislado antes de integrarlo.
