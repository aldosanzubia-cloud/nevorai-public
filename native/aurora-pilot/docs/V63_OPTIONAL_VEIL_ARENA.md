# V63 · Arena opcional Velo Gris

V63 adapta código de la revisión del PR #47 de Antigravity, commit exacto `9656ee6aafff9294bfac1a45520a0f0b2baa415c`, integrado selectivamente sobre V62. Los personajes ficticios Kael y Vesper y el técnico Elian, la escena, los poderes de fantasía y los efectos procedurales originales vienen de la contribución revisada. No se importó su manifiesto anterior ni sus capturas; no se cambió la licencia general del proyecto.

## Cómo jugar
- Explora Aurora normalmente. Cerca del mercado, el marcador «ARENA VELO GRIS · Práctica opcional» ofrece «Entrar a arena» cuando no hay una actividad prioritaria. También puedes ignorarlo.
- En la arena camina hacia el relé y acepta «Intervenir» si quieres el reto. Puedes usar pulso de energía, escudo arcano y esquiva, proteger a Elian y contener a los adversarios ficticios.
- «Salir» cancela el reto y «Volver a Aurora» sale de la escena de práctica. Esta última opción existe también antes de aceptar y después de terminar. El mundo original se conserva suspendido durante la práctica y se reactiva al volver.

La arena tiene su propia física, cámara, interfaz y salud/energía de práctica. No altera la salud persistente, economía, Vélix o partidas, ni otorga premios; no es una invasión obligatoria ni un encuentro dentro de la ciudad. Pausa la simulación al perder el foco y conserva el sonido elegido.

## Pruebas reproducibles
`godot --headless --editor --path . --import --quit`, `python3 tests/run_smokes.py`. Inicio real `res://scenes/aurora_app_shell.tscn`; escena autónoma de prueba `res://scenes/aurora_grey_veil_demo.tscn`; `main.tscn` conserva el punto de entrada de los casos históricos. Ejecuta `godot --headless --path . --script tests/v63_arena_host_independent.gd -- 30 host` o `60 ends`; `tests/v63_veil_independent.gd -- 30`/`60` comprueba la escena independiente con controles. Se usan clientes y guardados sintéticos, no se mide FPS en teléfono.
