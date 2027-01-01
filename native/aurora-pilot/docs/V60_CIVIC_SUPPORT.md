# V60 · Dos aliados, defensa opcional

La incursión del Umbral sigue siendo un reto ficticio local y voluntario, no una campaña obligatoria ni una guerra entre planetas. El objetivo original es sellar los dos ecos y esperar la llegada física de Izel.

## Cómo jugar
- Únete a la defensa en el punto de alerta de la pradera oeste.
- Puedes ignorar la baliza y completar la ruta de V59. O acércate al marcador **Ayuda opcional · Lior** y toca «Convocar a Lior».
- Lior camina físicamente desde su punto de aparición hasta una baliza de refugio. Solo cuando llega firme en el suelo se conceden ocho segundos extra, una única vez por intento. No es obligatorio para ganar.
- El reloj se congela si una alerta prioritaria oculta la defensa, al abrir un menú, al perder foco o si te alejas más de 13 m. El HUD indica pausa. Puedes abandonar en el punto de reunión; subir al rover o iniciar la escolta cancela la defensa.

Estos eventos no dan Vélix y no escriben cambios en la partida. Los dos ayudantes desaparecen cuando acaba el reto. Se mantienen el modelo animado y los recursos visuales existentes; no se añade ningún permiso, textura ni audio.

## Verificación reproducible
`godot --headless --editor --path . --import --quit` y `python3 tests/run_smokes.py`. Los casos independientes pueden ejecutarse con `godot --headless --path . --script tests/v60_defense_independent.gd -- 30 health` o con `60`, y `health`, `emergency`, `support`. Los casos usan guardados sintéticos y toques en la escena, no una prueba física en Android. No afirman FPS, GPU o batería del teléfono.
