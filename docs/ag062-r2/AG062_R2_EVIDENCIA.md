# AG-062-CIELO R2 — Evidencia Técnica y Visual

- **Rama**: `antigravity/aurora-cielo-humedad-ag062-r2`
- **Base verificada**: `origin/main` V78 (`9d8e3ca`, incluyendo tornado V77 `9a56649`: `BASE_RAIN_DIR`, `set_tornado_wind`, `tornado_local_wind`, `foliage_wind`).
- **Motor y entorno de captura**: `Godot Engine v4.8.stable.official.6b1d9928d`, renderer `gl_compatibility`, adaptador de escritorio `OpenGL API 4.5 (Core Profile) Mesa 25.2.8-0ubuntu0.24.04.5 - Compatibility - Using Device: Mesa - llvmpipe (LLVM 20.1.2, 256 bits)` bajo `xvfb-run`.
- **Compilación de shaders Compatibility**: `0` errores y `0` advertencias de shader para ambos shaders precompilados (`EQUIL_SHADER_CODE` y `ALTO_SHADER_CODE`).

## 1. Presupuesto geométrico, shaders y sobreimpresión real

| Perfil | Domo (tris / sup.) | Lecturas `textureLod` / fragmento | Capas visibles sobre el cielo | Sobreimpresión real (cámara normal) | Texturas / Luces / Colisiones nuevas |
| --- | --- | --- | --- | --- | --- |
| **Ahorro (0)** | `0` / `0` (oculto) | `0` | Solo fondo `ProceduralSkyMaterial` exacto V78 | `0%` (domo inactivo) | `0` / `0` / `0` |
| **Equilibrado (1)** | `360` / `1` | **`1`** (`az * 1.0`, periodo entero) | Fondo `ProceduralSkyMaterial` + `1` pasada no apilada del domo | `~30–45%` del encuadre superior (cielo visible); `0%` donde ocluyen edificios/techos opacos | `0` / `0` / `0` (reutiliza `aurora-cloud-cover-v72.png`) |
| **Alto (2)** | `360` / `1` | **`3`** (`az * 1.0`, `az * 2.0` paralaje entero, lectura solar) | Fondo `ProceduralSkyMaterial` + `1` pasada no apilada del domo | `~30–45%` del encuadre superior (cielo visible); `0%` donde ocluyen edificios/techos opacos | `0` / `0` / `0` (reutiliza `aurora-cloud-cover-v72.png`) |

- **Polo cenital cerrado**: abanico cenital hermético de `24` triángulos hasta el vértice único `(0, 76.0, 0)` (`zenith_gap_meters = 0.000 m`), sumado a `24 × 7 × 2 = 336` triángulos = **`360` triángulos / `1` superficie** (`<= 600` tris / `<= 2` sup., `mesh_rebuild_count = 1`).
- **Costura 360° eliminada**: se reemplazó `az * 1.5` por multiplicadores periódicos enteros (`az * 1.0` y `az * 2.0`) junto con `textureLod(...)` (sin salto de derivadas `dFdx/dFdy` en el corte `atan(d.x, -d.z)`).
- **Frecuencia de actualización**: `<= 5 Hz` estrictos por ventana móvil de `1.0 s` (`ATMO_UPDATE_INTERVAL = 0.205 s`, contadores separados `scheduled_atmo_updates` vs `profile_refresh_updates`).

## 2. Auditoría de paridad exacta en `Ahorro (0)` (ANTES V78 vs DESPUÉS R2)

Todos los parámetros de cielo, ambiente, sol, asfalto, aceras (`sw_override=false`, sin duplicación de material en `Context_paving_1_0`) y charcos coinciden exactamente entre `before_v78` y `after_r2`:

| Fase | `sky_top` | `sky_horizon` | `sky_curve` | `sun_color` | `road_r` | `sw_override` | `pud_vis` / `pud_r` / `pud_a` |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `4.0 s` Despejado | `(0.19, 0.36, 0.55)` | `(0.72, 0.83, 0.82)` | `0.15` | `(1.0, 0.92, 0.79)` | `0.9` | `false` | `false` / `0.25` / `0.0` |
| `17.5 s` Nublado | `(0.2105, 0.3053, 0.4064)` | `(0.5559, 0.6386, 0.6764)` | `0.15` | `(0.8838, 0.879, 0.8584)` | `0.9` | `false` | `false` / `0.25` / `0.0` |
| `38.0 s` Tormenta | `(0.22, 0.28, 0.34)` | `(0.48, 0.55, 0.61)` | `0.15` | `(0.83, 0.86, 0.89)` | `0.35` | `false` | `true` / `0.25` / `0.36` |
| `66.0 s` Secándose | `(0.19, 0.36, 0.55)` | `(0.72, 0.83, 0.82)` | `0.15` | `(1.0, 0.92, 0.79)` | `0.5665` | `false` | `true` / `0.25` / `0.208` |
| `77.5 s` Casi seco | `(0.19, 0.36, 0.55)` | `(0.72, 0.83, 0.82)` | `0.15` | `(1.0, 0.92, 0.79)` | `0.8991` | `false` | `false` / `0.25` / `0.0` |

## 3. Comparativas visuales reales (Godot 4.8 Compatibility)

### Alto (3-tap): ANTES (V78) vs DESPUÉS (R2) en 5 fases (`4.0`, `17.5`, `38.0`, `66.0`, `77.5 s`)
![Comparativa Alto 5 fases](compare_alto_5phases.png)

### Ahorro (0): ANTES (V78) vs DESPUÉS (R2) — Paridad exacta
![Comparativa Ahorro 5 fases](compare_ahorro_5phases.png)

### Equilibrado (1-tap), costura 360°, polo cenital cerrado y oclusión bajo techo
![Verificación Equilibrado, costura 360, polo cenital y refugio](verify_equil_seam_pole_shelter.png)

## 4. Limitaciones explícitas

- Las capturas gráficas y la verificación de compilación OpenGL Compatibility se realizaron en escritorio Linux sobre rasterizador por software `Mesa - llvmpipe (LLVM 20.1.2, 256 bits)`, y las pruebas funcionales/táctiles en Godot headless a `30 Hz` y `60 Hz` simulados.
- **No se midieron FPS reales ni coste de fill-rate en un teléfono Android físico ARM64**; dicha medición queda pendiente para verificación en dispositivo real durante la integración por Dot.
