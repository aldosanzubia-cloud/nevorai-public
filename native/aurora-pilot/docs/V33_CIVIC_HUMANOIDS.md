# V33: personajes de atención cívica

Mateo Vidal y Elena Solís dejan de usar figuras de cajas como presentación normal. Se reutiliza el modelo vestido con rig de 53 articulaciones y animaciones Idle/Walk in-place ya acreditado en el proyecto (activos MPFB/MakeHuman y Quaternius CC0). Se elimina la mochila de exploración en estas instancias; se diferencian color de uniforme, cabello, rostro y proporciones. No son dos modelos esculpidos desde cero. Se conserva una representación anterior como fallback si el rig no valida.

El aspecto sigue las velocidades físicas existentes, transiciones de 0.18 s y giro del actor original. No modifica colisiones, navegación, turnos de atención, transacciones bancarias, reparación municipal, guardado, ni las funciones de V32. La librería de animación no modifica los clips del jugador: si necesitan cambiar modo de repetición se duplica localmente el clip.

| Nivel | Triángulos por personaje | Superficies |
|---|---:|---:|
| Alto cercano | 10554 | 2 |
| Equilibrado cercano / Alto medio | 5670 | 2 |
| Medio / Ahorro cercano | 2834 | 2 |
| Lejano | 1360 | 2 |

Sin nuevos archivos de textura, modelos binarios, luces dinámicas o emisores de sombras. Las cuatro variantes duplican streams de malla, 1,282,348 bytes por personaje, 2,564,696 en ambos; corresponde a los streams serializados, no memoria GPU medida. En reposo lejano y modos no Alto se actualizan animaciones a 15 Hz. No se midió batería, FPS, p95 ni rendimiento GPU en Android físico.

Pruebas: 66 suites combinadas V32/V33; test específico de rig 412,570 comprobaciones a cada frecuencia fija de simulación 30/60. Comparación independiente de 1,000 frames por frecuencia: posiciones, giros, velocidad, rutinas, estados y colisiones originales idénticos; 454 aislamientos de recursos y 768 evaluaciones de poses ponderadas, además de banco y ayuntamiento a ambas frecuencias. En la transición deliberada entre caminar lento y reposo se observó penetración visual máxima de suelo de 11.29 mm; no cambia el cuerpo físico. Banco conserva 130+50=180 después de recargar. No es una prueba de un teléfono, ni se incluye un APK nuevo firmado.
