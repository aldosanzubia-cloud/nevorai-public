# V71 — Cielo de Aurora

Esta pasada añade una capa de nubes originales a la atmósfera existente,
integrada junto con los relieves arquitectónicos y las dos cubiertas
distintivas del mercado y la clínica (V71_FACHADAS_AURORA.md).
Desde el inicio y al caminar por la avenida, el tono de las nubes cambia
con el tiempo despejado, nublado y de tormenta. Las nubes son una imagen
estática proyectada sobre el cielo procedural, no simulación volumétrica.

La imagen assets/terrain/aurora-cloud-cover-v72.png es la revisión R2
creada expresamente para NÉVORAI, con dos densidades independientes,
perspectiva sobre el hemisferio horizontal, ruido interpolado determinista
y desvanecimiento hacia el horizonte. Se conserva el nombre original del
archivo para preservar hash e importación. Resolución 512×256 RGBA,
100,992 bytes PNG; importación lossless prevista 88,518 bytes.
La textura añade una muestra al material del cielo que ya existe, no nueva
geometría, iluminación, colisión, material, partícula ni bucle de ejecución.
La modulación cromática reutiliza la actualización meteorológica de 5 Hz.
Clima, suelo, lluvia, guardado y presupuesto de la escena anterior quedan
intactos. tests/cloud_gate.gd verifica su material y las propiedades del
ciclo climático completo en los tres perfiles, no rasterizado ni FPS.

Proveniencia: arte original, generado sin imágenes de terceros, recursos
descargados ni servicios de pago. tools/cloud-v72/make_clouds.py, copia
exacta del generador propio, queda como fuente de reproducibilidad;
usa NumPy/Pillow únicamente como herramientas de desarrollo. Para
reproducir sin sobrescribir el recurso aprobado, copiar el script a un
directorio de trabajo separado, crear la subruta
candidate/aurora-pilot/assets/terrain y ejecutarlo allí. Comparar el
SHA-256 antes de cualquier sustitución. Véase
tools/cloud-v72/ATTRIBUTION.md.

SHA-256 de la imagen aprobada:
5912ac1638cd5cbb68fff5250ac1a380b1de21223ac76997a386c9631c00c5c8.

La geometría combinada de fachadas y cubiertas añade exactamente
1,552 triángulos y 9 superficies opacas sobre V70. Las nubes no añaden
triángulos. Esta es una mejora visual estilizada, no un resultado
fotorrealista, captura de Android ni medición de FPS. Las pruebas del
teléfono siguen pendientes.

### Comparación en dispositivo real
Con el mismo perfil y cámara, compara V70 y V71 en la avenida junto al Mercado y la Clínica, bajo cielo despejado y en tormenta. Gira la cámara hacia el horizonte y 360 grados para comprobar la unión panorámica, la transición durante el cambio de tiempo y que la cobertura no ilumine de más la tormenta. Mide FPS y p95 con la medición local en ventanas de recorrido equivalentes. Las pruebas headless y las reconstrucciones técnicas no son mediciones de la GPU ni de FPS en el teléfono.
