---
name: mcp-smoke-tester
description: >-
  Usar después de modificar scripts, instancias o mapa en Roblox Studio MCP para ejecutar una verificación rápida post-cambio.
---

# Checklist de Verificación Rápida (Smoke Test MCP)

Ejecutar en orden tras cualquier cambio en Studio (sin escanear `game` completo):

1. **Sin duplicados y activos:** Inspeccionar solo las carpetas modificadas (`ServerScriptService.Server`, `ReplicatedStorage.Shared`, `StarterPlayer.StarterPlayerScripts.Client`) y confirmar que no hay scripts duplicados y `Disabled == false`.
2. **Rutas y contratos:** Confirmar que los nombres de `require()`, `WaitForChild()` y `RemoteEvents` coinciden exactamente (incluyendo mayúsculas) con `ARCHITECTURE.md`.
3. **Tags y Prompts:** Verificar en el área modificada que los `CollectionService` tags (`AnomalyNode`, `ContainmentCapsule`, `EscapedAnomaly`), `Attributes` clave y `ProximityPrompt` (`ActionText`, `MaxActivationDistance`) existen y tienen valores válidos.
4. **Playtest en consola:** Ejecutar `start_stop_play` en modo Play, esperar unos segundos y revisar `get_console_output` buscando 0 errores de sintaxis, nil refs o warnings críticos.
5. **Limpieza:** Detener el playtest con `start_stop_play` antes de reportar el resultado al usuario.
