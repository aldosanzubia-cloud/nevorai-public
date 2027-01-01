# Aurora V27 — HUD adaptable y ajustes plegables

Integración del [PR #5 de Antigravity](https://github.com/aldosanzubia-cloud/nevorai-public/pull/5), revisión b1646c43b624b2e14198fae4882c89ddff0e648e, encima de V26. Se conserva su aportación de un icono compacto para gráficos, sonido y medición, panel plegable, regiones lógicas adaptativas y caché de estilos HUD. Se mantienen los controles de cámara y movimiento V25 y el horizonte V26.

## Correcciones comprobadas durante la integración

- Se invalidan pulsaciones de calidad, ajuste y controles de juego retenidas al cambiar de vista/medición. Evita que soltar un dedo de un menú anterior cambie el perfil o dispare una acción. Los arrastres de joystick y cámara legítimos se conservan independientes.
- Los ajustes no se abren durante teléfono o comercio; restauran su estado plegado al salir. El arrastre de ratón derecho sobre HUD visible o modal no produce rotación accidental.
- El diálogo se recoloca ante la altura real del cajón desplegado y la lectura local, incluso con formato de diagnóstico de impacto, evitando el solapamiento observado en regiones lógicas estrechas. La medición se conserva.
- Los textos completos de acciones contextuales se ajustan al ancho útil de los botones, incluyendo «Recoger fragmentos», en lugar de truncarse.

## Evidencia y límites

59/59 pruebas generales de fuente privada equivalente; 364 comprobaciones independientes a cada cadencia simulada de 30 y 60, y 12 reejecuciones complementarias de pruebas relevantes sobre la combinación V27. En los recursos exactos del APK se aprobaron 14/14 reejecuciones a 30/60; los 76 scripts compilados y referencias del nuevo paquete coinciden byte a byte con una exportación independiente de la fuente auditada. Las pruebas cubren dimensiones lógicas 740×360, 844×390, 390×780 y 320×650, controles simultáneos, menú plegable, teléfono y comercio, datos sintéticos, regresiones V25 y horizonte V26. El proyecto sigue configurado para orientación horizontal y aspecto de canvas fijo: los tamaños verticales son fixtures de geometría, no soporte de rotación real. No se ha medido rendimiento en teléfono Android ni el comportamiento de gestos de navegación que el sistema operativo puede consumir antes de Godot.

No se añaden permisos, dependencias, cambios de paquete, nuevas llamadas reales, ni instaladores. El preset público mantiene `package/signed=false`. Las pruebas deben usar datos sintéticos; no afirmar FPS de teléfono a partir de cadencia headless.
