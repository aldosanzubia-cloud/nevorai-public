# V48 — Rover civil de Aurora

Primer vehículo conducible del piloto, original, civil y de uso voluntario.
Aparece estacionado en la zona este, posición X=35, Z=46,5 (al sur de la
comisaría). Acércate desde el paseo sur, toca «Subir al rover» y usa el mismo
joystick táctil o WASD. La dirección se adapta a la cámara; se acelera de
forma gradual hasta 5,5 m/s (19,8 km/h), gira progresivamente y puede retroceder
a 2,2 m/s. Suelta el joystick para frenar. El texto del HUD indica la velocidad
y obstáculos/límites de la zona este. Para bajar, el rover debe estar detenido
y disponer de una posición libre en uno de sus lados o detrás. El vehículo
queda donde lo dejaste durante la sesión, y vuelve a su puesto al recargar.

El circuito de práctica mantiene el centro del vehículo dentro de
X=25,65–42,35 y Z=31,65–53,35 m. Las paredes, edificios y habitantes existentes
también limitan físicamente la conducción. No hay salto con el rover,
armas, daños, llamadas reales, transporte automático ni cambios en partidas.

Modelo original de cuatro ruedas con cabina, cristales, capó, luces no
emisivas, guardabarros y portaequipajes. LOD cercano 1.678 triángulos; lejano
734; cinco superficies, ruedas de 0,27 m de radio, dos mallas de carrocería
y dos mallas de rueda reutilizadas. Sin texturas externas, sombras nuevas,
luces o dependencias. Una cápsula de jugador se desactiva únicamente al
conducir, se restaura al bajar y se comprueba el suelo y el espacio libre.
La cámara se amplía suavemente a 5,2 m con el control de giro existente.
El audio de pasos del jugador se silencia al conducir, sin alterar lluvia o
otros personajes. El foco perdido suprime el mando y frena el vehículo.

No se crea un campo de guardado para el automóvil: subir, conducir y bajar
no cambian el saldo ni otros datos. La prueba native rover usa eventos
táctiles reales en la escena principal, incluye acceso fuera de alcance,
rayo físico de colisión, aceleración, giro, retroceso, límite, desmonte y
restauración de los controles. La prueba independiente también conduce contra
la pared de la comisaría y verifica rechazo del acceso bloqueado y salida sin
espacio con las capas reales de colisión.

Estos son resultados de simulación de escritorio a 30/60 Hz, no mediciones
de FPS, batería, temperatura o rendimiento gráfico de un Android físico.
No se presenta el modelo estilizado como fotorrealista.
