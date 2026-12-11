# Reglas de Desarrollo: Roblox Studio + Blender MCP (Anomaly Lab)

## 1. Control de Tokens y Ejecución por Módulos
- **Ejecución por fases:** Dentro de una fase aprobada (o usando `/goal`), avanza de corrido módulo por módulo y verifica al terminar cada bloque sin pedir confirmación intermedia; detente únicamente al cerrar la fase o si una herramienta MCP falla 2 veces seguidas.
- **No escanees todo el árbol:** Al usar `Roblox_Studio` o `blender` MCP, consulta únicamente la ruta o colección exacta a modificar (ej. `ServerScriptService.Server.Services`). Evita escanear todo `Workspace` o `game`.
- **Edición quirúrgica:** Modifica solo la función o bloque necesario en scripts existentes en lugar de reescribir archivos completos innecesariamente.
- **Respuestas concisas:** No expliques conceptos básicos de Luau o Blender. Responde con: (1) qué se creó/modificó, (2) resultado de la verificación y (3) siguiente paso sugerido en máximo 2 líneas.

## 2. Arquitectura Estándar de Roblox (Luau + Rojo)
- **Separación estricta Cliente/Servidor:**
  - Dinero, RNG/mutaciones, rupturas de cápsula, fugas y `DataStore` (claves con `UserId`) viven **exclusivamente** en `src/server` (`ServerScriptService.Server`).
  - Visuales, tweens, partículas, Audio API (`AudioPlayer`/`AudioEmitter`) y UI viven en `src/client` (`StarterPlayerScripts.Client`) o `StarterGui`.
- **Fuentes únicas de verdad:** Toda configuración de anomalías, mutaciones, precios, tiempos y probabilidades va en `ModuleScripts` dentro de `src/shared/Config` (`ReplicatedStorage.Shared.Config`), sin valores mágicos hardcodeados.
- **Seguridad en Remotes:** Valida siempre en servidor distancia, propiedad de cápsula, cooldowns y tipos de datos en cada `RemoteEvent` / `RemoteFunction`.

## 3. Protocolo de Verificación Obligatoria (MCP)
Antes de dar por terminada cualquier tarea:
- **En Roblox Studio MCP:**
  1. Verifica que cada `Script`, `LocalScript` y `ModuleScript` esté en el servicio correcto y con `Disabled = false` (salvo plantillas).
  2. Comprueba que todos los `require()`, `WaitForChild()` y nombres de `RemoteEvents` coincidan exactamente con `ARCHITECTURE.md` y la jerarquía real del lugar.
  3. Ejecuta `start_stop_play` y revisa `get_console_output` para confirmar 0 errores de sintaxis o runtime.
- **En Blender MCP:**
  1. Mantén mallas *low-poly* (< 4,000 tris por asset), centradas en `(0, 0, 0)` con origen en la base, escala/rotación aplicadas y piezas separadas por función (ej. `BasePedestal`, `GlassCylinder`, `TopCap`, `CoreAnomaly`).
  2. Verifica la orientación de normales y nomenclatura limpia antes de exportar.

## 4. Límite de Reintentos y Mapa Vivo
- Si una llamada MCP falla **2 veces seguidas** por el mismo motivo, detente inmediatamente, muestra el error exacto y pide intervención manual.
- Actualiza `ARCHITECTURE.md` (manteniéndolo ≤ 60 líneas) cada vez que agregues un `ModuleScript`, `RemoteEvent`, `Tag` o producto de monetización.
