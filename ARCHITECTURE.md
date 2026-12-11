# ARCHITECTURE.md — Anomaly Lab (Mapa Vivo, máx. 60 líneas)

## 1. Módulos Rojo (`default.project.json`)
- `src/shared/` -> `ReplicatedStorage.Shared`
  - `init.luau` [activo]
  - `Config/AnomalyConfig.luau` [activo] — Rarezas, mutaciones, cápsulas, cráter y helpers
  - `Config/MonetizationConfig.luau` [plan] — IDs y efectos de Gamepasses / DevProducts
  - `Net/Remotes.luau` [activo] — Registro único de `RemoteEvents`
- `src/server/` -> `ServerScriptService.Server`
  - `init.server.luau` [activo] — Arranque de servicios y ciclo de jugadores
  - `Services/DataService.luau` [activo] — `DataStore` (`User_<UserId>` RTBF), auto-save 60s, offline cap 4h
  - `Services/LabMapService.luau` [activo] — Mapa idempotente (cráter + 4 estaciones x 4 cápsulas)
  - `Services/AnomalySpawnService.luau` [activo] — Cráter central y captura validada en servidor
  - `Services/CapsuleService.luau` [activo] — Depósito, visuales, ingreso/s y cobro de efectivo
  - `Services/MonetizationService.luau` [plan] — `ProcessReceipt`, Gamepasses y Tormenta Global
- `src/client/` -> `StarterPlayer.StarterPlayerScripts.Client`
  - `init.client.luau` [activo] — Arranque de controladores
  - `Controllers/HudController.luau` [activo] — HUD responsive PC/móvil (`PreferredInput`) y toasts
  - `Controllers/CapsuleVisualController.luau` [plan] — Tweens, vibración, partículas y Audio API

## 2. RemoteEvents (`ReplicatedStorage/Remotes`)
- `CaptureAnomaly` (C->S) [activo]: Recoger núcleo del cráter (`nodeId`)
- `DepositAnomaly` (C->S) [activo]: Depositar anomalía en cápsula propia (`capsuleIndex`)
- `CollectCash` (C->S) [activo]: Cobrar efectivo acumulado en estación
- `PlayerDataSync` (S->C) [activo]: Snapshot inicial, estado en mano, tasa/s y toasts
- `OverloadCapsule`, `EmergencyStabilize`, `AnomalyEscaped`, `ServerEventState` [reservados Fase 2]

## 3. CollectionService Tags & Attributes
- `AnomalyNode`: Núcleos en cráter (`NodeId`, `AnomalyId`, `Rarity`, `ExpiresAt`)
- `ContainmentCapsule`: Cápsulas (`StationIndex`, `CapsuleIndex`, `OwnerUserId`, `AnomalyId`, `Mutation`, `CashPerSec`)
- `EscapedAnomaly` [plan Fase 2]: Anomalía fugada (`EscapeId`, `ValuePerSec`, `ExpiresAt`)

## 4. Monetización (IDs pendientes de crear en Fase 3 vía Open Cloud)
- Gamepasses: `AutoCollect` (0), `DoubleCapsules` (0), `MutationRadar` (0), `StabilizerShield` (0)
- DevProducts: `EmergencyStabilize` (0), `QuantumStormGlobal` (0), `InstantCashBoost` (0)
