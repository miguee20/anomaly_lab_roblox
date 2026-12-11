# ARCHITECTURE.md — Anomaly Lab (Mapa Vivo, máx. 60 líneas)

## 1. Módulos Rojo (`default.project.json`)
- `src/shared/` -> `ReplicatedStorage.Shared`
  - `init.luau` [activo]
  - `Config/AnomalyConfig.luau` [activo] — Rarezas, mutaciones, sobrecarga, fugas y helpers
  - `Config/MonetizationConfig.luau` [activo] — Catálogo Gamepasses / DevProducts (4 + 3)
  - `Net/Remotes.luau` [activo] — Registro único de `RemoteEvents` (11 eventos)
- `src/server/` -> `ServerScriptService.Server`
  - `init.server.luau` [activo] — Arranque de servicios y ciclo de jugadores
  - `Services/DataService.luau` [activo] — `DataStore` (`User_<UserId>` RTBF), cargas y boosts
  - `Services/LabMapService.luau` [activo] — Mapa idempotente (cráter + 4 estaciones x 4 cápsulas)
  - `Services/AnomalySpawnService.luau` [activo] — Cráter central + mejora de rareza en Tormenta
  - `Services/EscapeService.luau` [activo] — Fugas de 20s, alarma global y minijuego de captura
  - `Services/CapsuleService.luau` [activo] — Depósito, sobrecarga protegida/riesgo e ingreso/s
  - `Services/MonetizationService.luau` [activo] — `ProcessReceipt`, Gamepasses, AutoCollect y Tormenta
- `src/client/` -> `StarterPlayer.StarterPlayerScripts.Client`
  - `init.client.luau` [activo] — Arranque de controladores
  - `Controllers/HudController.luau` [activo] — HUD PC/móvil, Tienda UI, Tormenta, alarma y minijuego
  - `Controllers/CapsuleVisualController.luau` [activo] — Tweens y partículas en sobrecarga/ruptura

## 2. RemoteEvents (`ReplicatedStorage/Remotes`)
- Fase 1: `CaptureAnomaly`, `DepositAnomaly`, `CollectCash`, `PlayerDataSync` [activos]
- Fase 2: `OverloadCapsule`, `AnomalyEscaped`, `CaptureEscaped`, `CapsuleEffect` [activos]
- Fase 3: `RequestPurchase` (C->S) [activo], `ServerEventState` (S->C) [activo], `EmergencyStabilize`

## 3. CollectionService Tags & Assets 3D (`assets/models/`)
- Tags: `AnomalyNode`, `ContainmentCapsule`, `EscapedAnomaly`
- Blender GLB exportados: `AnomalyCapsule.glb` (208 tris), `AnomalyCore.glb` (340 tris)

## 4. Monetización (IDs en `MonetizationConfig.luau`, pendientes de asignar)
- Gamepasses: `MutationRadar` (99 R$), `AutoCollect` (149 R$), `DoubleCapsules` (249 R$), `StabilizerShield` (299 R$)
- DevProducts: `EmergencyStabilize` (39 R$), `InstantCashBoost` (79 R$), `QuantumStormGlobal` (149 R$)
