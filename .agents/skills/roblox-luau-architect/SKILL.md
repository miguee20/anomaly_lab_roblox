---
name: roblox-luau-architect
description: >-
  Usar al crear o modificar scripts Luau, servicios de servidor, controladores de cliente, DataStores o RemoteEvents en el proyecto Anomaly Lab (roblox_game).
---

# Arquitectura Luau para Anomaly Lab

## Convención de Carpetas (Rojo)
- `src/shared/Config/` (`ReplicatedStorage.Shared.Config`): tablas de datos puras (anomalías, mutaciones, cápsulas, monetización).
- `src/shared/Net/` (`ReplicatedStorage.Shared.Net`): creador/registro tipado de `RemoteEvents` y `RemoteFunctions`.
- `src/server/Services/` (`ServerScriptService.Server.Services`): `DataService`, `EconomyService`, `CapsuleService`, `AnomalySpawnService`, `MonetizationService`.
- `src/client/Controllers/` (`StarterPlayerScripts.Client.Controllers`): `HudController`, `CapsuleVisualController`, `AudioController`, `PromptController`.

## Patrón Obligatorio de DataStore
- Claves por jugador con `UserId`: `"Player_" .. tostring(player.UserId)` (cumple RTBF).
- Lectura/escritura protegida con `pcall` y reintento breve (máx. 3 intentos con backoff).
- Auto-guardado cada 60s, guardado en `Players.PlayerRemoving` y `game:BindToClose()` esperando a que terminen los guardados activos.
- Lock de sesión en memoria en el servidor (rechaza mutaciones de estado antes de que cargue el perfil).

## Validación de Remotes y APIs Modernas
- En todo `OnServerEvent`: validar `typeof(...)`, rangos finitos (`math.isfinite`), cooldown por jugador, propiedad (`capsule:GetAttribute("OwnerUserId") == player.UserId`) y distancia máxima al interactuar.
- Usar `AudioPlayer` + `AudioEmitter` + `Wire` para sonido moderno, `UserInputService.PreferredInput` para prompts/UI PC y móvil, y `PolicyService` antes de cualquier azar pago.
- Antes de usar APIs nuevas en Studio, consultar `get_best_practices` del MCP `Roblox_Studio`.
