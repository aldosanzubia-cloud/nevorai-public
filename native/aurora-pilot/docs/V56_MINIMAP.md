# V56 · Mapa de exploración de Aurora (reconstruido)

La copia de desarrollo anterior no llegó a publicarse. Esta implementación reconstruye su alcance desde la V55 verificada, sin afirmar que recuperó idénticos bytes.

El mapa compacto del HUD muestra una vista esquemática métrica con norte arriba del distrito físico. Incluye brújula, las seis rutas realmente colocadas por AuroraLandscape, los triángulos de la avenida dibujados por el contexto original verificado (incluidos recortes municipales y reparaciones), y hasta ocho edificios o servicios existentes: mercado, clínica, banco, comisaría, ayuntamiento, observatorio, depósito y taller. En la escena nominal hay 31 triángulos de pavimento proyectados, no vías inventadas. Cada símbolo corresponde a la ubicación física de un edificio o servicio, no a ruta automática, entrada garantizada ni destino de teletransporte. La extensión este solo aparece si la expansión ha sido validada. Sin el contexto de terreno autenticado no se dibuja la avenida ni se inventan puntos ausentes.

La flecha blanca representa posición y orientación física actuales del explorador (orientación del rover si conduce). El botón **Mapa · −/+** muestra y oculta la tarjeta sin detener el desplazamiento. El dibujo es pasivo: los gestos de cámara permanecen disponibles incluso encima del mapa. Los menús modales, el área segura y tamaños lógicos estrechos tienen prioridad; el mapa desaparece si no cabe. Al volver conserva la elección abierto/cerrado de la sesión. No se modifica el guardado ni se añaden permisos, dependencias o cámaras.

En el lienzo de referencia 1280×720 el mapa ocupa 330×210 píxeles (x768, y72) y el botón 126×44 (x768, y18). En tamaños lógicos menores a una escala de .65 o en retrato se oculta para evitar superposiciones e ilegibilidad. Android conserva el lienzo de juego horizontal adaptable. Usa únicamente dibujo 2D y fuentes nativas. Muestrea como máximo 10 Hz, redibuja únicamente ante cambios de posición/dirección suficientes o de disposición de interfaz, y el cálculo de layout se omite si sus entradas son idénticas. No actualiza cuando se oculta, pierde foco, entra en pausa o segundo plano; las suspensiones de aplicación, ventana y árbol se consideran separadamente.

## Cómo probar

- Mira la flecha cerca del símbolo M al iniciar. Camina por avenida y gira: los puntos son fijos y la flecha sigue tu explorador.
- Pulsa **Mapa · −**, vuelve a mostrarlo y desliza encima del dibujo para mirar, no para viajar.
- Abre Ajustes o el Teléfono: el mapa se oculta y reaparece cuando haya espacio. Usa norte y los ocho símbolos para orientarte, sin asumir que todos los terrenos son caminables.
- Ejecuta godot --headless --path . --fixed-fps 60 --script tests/minimap_smoke.gd para probar datos reales, entrada táctil, posición, orientación, layouts y pausa. Las pruebas headless no miden FPS ni legibilidad de teléfono real.
