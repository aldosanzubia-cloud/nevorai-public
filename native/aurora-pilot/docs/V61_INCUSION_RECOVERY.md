# V61 · La pradera recupera su señal

Una incursión ficticia del Umbral ignorada o fallida puede dejar una baliza cívica dañada en el extremo suroeste de Aurora. Contenerla o abandonar voluntariamente la defensa no provoca este daño. El efecto es local, de la sesión actual; no implica destrucción de una ciudad entera ni pérdida económica o de guardado.

## Cómo jugar
- Si la defensa local no se atiende o falla, busca el marcador **BALIZA DAÑADA** al sur de la pradera oeste.
- Acércate a la caja **REPUESTOS** y toca «Recoger repuestos». Se muestra un kit junto al personaje mientras lo lleva.
- Puedes devolverlo a la caja o caminar a la baliza y tocar «Restaurar baliza». La pieza torcida y fragmentos se sustituyen por una baliza erguida con emisor verde.
- El reto es opcional. Durante una defensa activa o prioridad de emergencia el repuesto no se pierde; se podrá continuar después. Un incidente adicional no duplica los suministros ni acumula más escombros si ya existe una reparación pendiente.

Las rutas anteriores, el sistema municipal, el Mirador, el inventario y los Vélix se mantienen; el efecto no se conserva al cerrar y abrir la partida. No se añaden luces, sombras, texturas, permisos ni colisiones. La recompensa es el cambio visible de la baliza, no dinero.

## Verificación reproducible
`godot --headless --editor --path . --import --quit` y `python3 tests/run_smokes.py`. Prueba independiente: `godot --headless --path . --script tests/v61_reconstruction_independent.gd -- 30 ignored` (también 60 y modos failed/success). Se comprueban acciones táctiles reales en la escena principal, guardados sintéticos y geometría del HUD. No constituyen una medición de FPS/raster/batería de un teléfono.
