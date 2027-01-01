# Aurora · piloto nativo V48

Proyecto Godot 4.8 con renderer **Compatibility**. Contiene una zona explorable, mercado y clínica con acabados de entrada, señalización diferenciada y cruces peatonales en la avenida, habitantes con profesiones, recursos y construcción del refugio, depósito y taller con acabados arquitectónicos, fabricación y comercio, tormentas y un meteorito optativo con cráter persistente, una misión posterior al impacto y estado local. Integra el control táctil progresivo, cámara adaptativa en tercera persona y salto mejorado, a partir del PR #3 de Antigravity revisado y corregido. También refina las siluetas de árboles y edificios del horizonte con apoyos visuales asentados al terreno. El HUD incorpora el panel plegable de ajustes de Antigravity (PR #5), revisado y corregido. La orientación Android sigue bloqueada horizontalmente y las pruebas verticales son de geometría lógica. Incluye un primer puesto municipal al aire libre, con Elena y solicitud voluntaria de reparación del taller, integrada desde PR #8 y revisada. V29 corrige cuatro jardineras flotantes con bordes de piedra, tierra y raíces integradas; conserva terreno, colisiones y rutas. V30 sustituye seis tarjetas de follaje del árbol norte por 12 ramas conectadas y 24 grupos de hojas en detalle cercano, con LOD de 12 grupos a distancia. V31 integra el primer módulo bancario de Aurora de Antigravity (PR #11), revisado y corregido: Mateo Vidal atiende depósitos y retiros ficticios de Vélix. No genera dinero real ni intereses. El banco es un pabellón inicial con NPC provisional, sin adaptación de cámara o protección climática interior todavía. V32 completa los materiales de asfalto, aceras y bordillos de la avenida en 15 caras originales, sin aumentar geometría ni recursos de textura. V33 reemplaza las figuras provisionales de Mateo y Elena por modelos animados con malla vestida, esqueleto de 53 articulaciones y detalle adaptativo a cuatro niveles. No cambia sus funciones. V34 añade una ambulancia física de apoyo a Nara con dos destinos, retorno seguro y luces y sirena local. No transporta al jugador ni lo cura por llegar. V35 reconstruye la cara posterior y laterales del monumento de cristal con paneles, vidrio y base asentada al relieve, manteniendo el original cuerpo sólido. V36 convierte la sucursal bancaria ya accesible en un interior protegido de la lluvia, con cámara compacta, audio y suelo interior y acabados propios; conserva la transacción. V37 construye un Ayuntamiento físicamente recorrible de 27.02 m², con acceso este, ventanas y sala de atención de Elena; protege de clima y conserva el trámite municipal. V38 convierte el acceso del Ayuntamiento en una puerta automática telescópica de cuatro hojas físicas, con apertura anticipada y cierre protegido ante personajes. V39 añade acceso automático de dos hojas físicas con acabado médico a la clínica y reutiliza el controlador de puertas, conservando el circuito de atención y la ambulancia. V40 optimiza las ruedas de la ambulancia a distancia (838 frente a 1.110 triángulos en el vehículo), con histéresis y el detalle cercano original. Mismas rutas, luces, sirena y colisiones. V41 mejora las cuatro farolas de la avenida con un diseño original de mayor detalle y difusores que responden al clima. Mantiene las colisiones y no añade luces dinámicas. V42 incorpora una escena independiente y recorrible de prueba de la comisaría (recepción, sala de espera y oficina), adaptada de la aportación revisada de Antigravity PR #25. No está colocada todavía en el mapa principal: se necesita una parcela nueva libre de rutas y un acceso adaptado al terreno. V43 añade 500 m² físicamente conectados al este (4.148 m² brutos en total), donde se podrá ubicar la comisaría después de preparar su cimentación. Los cinco bloques antiguos permanecen idénticos; el nuevo sector y horizonte se comprueban con recorridos táctiles. V44 sitúa la comisaría de V42 en la nueva parcela este, sobre una cimentación adaptada al terreno y un acceso físico continuo. El jugador puede caminar hasta ella, recorrer la recepción, sala de espera y oficina, y salir. El techo protege de la lluvia; la cámara y el audio se ajustan al interior. V44 todavía no tenía agentes policiales. V45 incorpora a Iria Ríos, guardia cívica de Aurora, con uniforme propio, animaciones Idle/Walk y cuatro niveles de detalle. Recorre un tramo físico detrás de la recepción y regresa al puesto cuando se acerca un visitante; se puede conversar mediante el botón «Hablar con Iria Ríos» frente a la ventanilla central. Sus indicaciones reflejan el clima y las alertas del meteorito. No modifica partidas ni economía, ni habilita combate, vehículos policiales, detenciones o llamadas a servicios reales. V46 ajusta la silueta de los modelos de Iria, Elena y Mateo: cabeza más proporcionada, calzado más estrecho y corto, hombros definidos, cuello y distintivos ajustados. Se mantienen esqueleto, pesos, animaciones, cuatro niveles de detalle, texturas existentes y colisiones. No se trata de nuevos modelos fotorrealistas: la estética sigue siendo estilizada. V47 añade impactos de lluvia animados sobre los seis charcos originales de la avenida: ondas que se expanden, cambian de punto y se disipan según la intensidad de lluvia y humedad, con un único lote de instancias adaptado a cada perfil gráfico. Sin lluvia, bajo techo o con la aplicación en pausa no aparecen. V48 añade el primer rover civil conducible. Está estacionado al sur de la comisaría en el nuevo distrito este. Acércate a pie, toca «Subir al rover», conduce con el joystick o WASD y suelta el control para frenar. Toca «Bajar del rover» al detenerte; necesita espacio libre real. Es un circuito de práctica local, no un vehículo de combate ni transporte entre mundos, y no altera el guardado. Es un piloto original de mundo abierto, no una afirmación de calidad AAA o de rendimiento de teléfono ya medido.

## Ejecutar

1. Instala [Godot 4.8](https://godotengine.org/download/) en un escritorio. Para Android, necesitas también sus plantillas de exportación y el SDK/JDK requeridos por Godot.
2. Abre `project.godot` en el editor y deja importar los recursos. Pulsa F5 para ejecutar la escena principal.
3. Teclado: WASD, ratón (botón derecho + mover), espacio, E para acción contextual, F para hablar, Enter/Escape para confirmación/cancelar. Los controles táctiles equivalentes se muestran en pantalla.
4. Por defecto, el guardado real se activa en Android. Las pruebas de escritorio usan rutas aisladas de guardado sintético.

Para arrancar desde el directorio del proyecto:

```sh
godot --editor --path .
godot --path .
```

## Pruebas reproducibles

```sh
godot --headless --path . --editor --import --quit
python3 tests/run_smokes.py
```

El runner requiere Python 3 y Godot en PATH (en Linux). Usa perfiles de datos temporales y casos sintéticos; no lee partidas personales. Crea cinco archivos sintéticos con esquemas antiguos para las pruebas de contratos de migración. Estas pruebas no constituyen mediciones de FPS, GPU, batería o temperatura por sí mismas. La [medición local](docs/ANDROID_FRAME_DIAGNOSTICS.md) del juego existe para usarla en un dispositivo real.

## Exportación local Android

Consulta la [guía oficial](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html). El preset conserva la configuración original ARM64 (minSDK24, target36), Compatibility, código 48 y paquete `com.nevorai.aurora`, sin permiso de Internet. Se ha establecido **sin firma** deliberadamente para esta copia de código:

```sh
godot --headless --path . --export-debug 'Android APK · Aurora piloto' build-local.apk
```

El APK sin firma no es instalable ni actualiza la app anterior. La copia no incluye claves, contraseñas ni plantillas del editor. Para tu entorno de desarrollo, configura tu firma y un identificador de paquete de prueba distinto mediante el editor local. Nunca publiques claves o credenciales, y no desinstales una versión previa para forzar una actualización.

## Arte y licencias

Los GLB exportados y texturas necesarios para ejecutar el piloto están incluidos. En `asset-source/` hay scripts de autoría y un Blender del mercado con imágenes empaquetadas y rutas relativas (no hay datos de otras aplicaciones). Algunos generadores de arte usan Python/NumPy/Pillow o requerían materiales de fases anteriores; no son necesarios para ejecutar, probar ni exportar el piloto.

Consulta [THIRD_PARTY_NOTICES.md](../../THIRD_PARTY_NOTICES.md), las licencias originales en `assets/` y documentos de origen en `docs/provenance/`. El código no recibe una licencia de reutilización general por estar visible. 

## Probar la comisaría independiente V42

Abre `scenes/aurora_police_demo.tscn` y ejecuta F6 en Godot. Usa WASD/flechas, clic derecho y movimiento del ratón para cámara y espacio para saltar; en una pantalla táctil, joystick izquierdo, zona de cámara derecha y botón de salto. Es una demostración aislada: no hay policías activos ni conexión con partidas del mapa principal. No instala ni modifica el APK anterior.
