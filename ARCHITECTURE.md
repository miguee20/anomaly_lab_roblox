# ARCHITECTURE.md — Anomaly Lab (Mapa Vivo, máx. 60 líneas)

## 1. Módulos Rojo (`default.project.json`)
- `src/shared/` -> `ReplicatedStorage.Shared`
  - `init.luau` [activo]
  - `Config/AnomalyConfig.luau` [activo] — Rarezas, mutaciones, sobrecarga, fugas y helpers
  - `Config/MonetizationConfig.luau` [plan] — IDs y efectos de Gamepasses / DevProducts
  - `Net/Remotes.luau` [activo] — Registro único de `RemoteEvents` (10 eventos)
- `src/server/` -> `ServerScriptService.Server`
  - `init.server.luau` [activo] — Arranque de servicios y ciclo de jugadores
  - `Services/DataService.luau` [activo] — `DataStore` (`User_<UserId>` RTBF), auto-save 60s, offline cap 4h
  - `Services/LabMapService.luau` [activo] — Mapa idempotente (cráter + 4 estaciones x 4 cápsulas)
  - `Services/AnomalySpawnService.luau` [activo] — Cráter central y captura validada en servidor
  - `Services/EscapeService.luau` [activo] — Fugas de 20s, alarma global y minijuego de captura
  - `Services/CapsuleService.luau` [activo] — Depósito, sobrecarga, ruptura/reparación e ingreso/s
  - `Services/MonetizationService.luau` [plan] — `ProcessReceipt`, Gamepasses y Tormenta Global
- `src/client/` -> `StarterPlayer.StarterPlayerScripts.Client`
  - `init.client.luau` [activo] — Arranque de controladores
  - `Controllers/HudController.luau` [activo] — HUD PC/móvil (`PreferredInput`), alarma y minijuego
  - `Controllers/CapsuleVisualController.luau` [activo] — Tweens y partículas en sobrecarga/ruptura

## 2. RemoteEvents (`ReplicatedStorage/Remotes`)
- `CaptureAnomaly` (C->S) [activo]: Recoger núcleo del cráter (`nodeId`)
- `DepositAnomaly` (C->S) [activo]: Depositar anomalía en cápsula propia (`capsuleIndex`)
- `CollectCash` (C->S) [activo]: Cobrar efectivo acumulado en estación
- `PlayerDataSync` (S->C) [activo]: Snapshot inicial, estado en mano, tasa/s y toasts
- `OverloadCapsule` (C->S) [activo]: Sobrecargar cápsula propia (`capsuleIndex`)
- `AnomalyEscaped` (S->C) [activo]: Alarma global, fin de fuga y apertura de minijuego
- `CaptureEscaped` (C->S) [activo]: Intento de captura en minijuego (`escapeId`, `hitSuccess`)
- `CapsuleEffect` (S->C) [activo]: Efectos visuales de sobrecarga exitosa o ruptura
- `EmergencyStabilize`, `ServerEventState` [reservados Fase 3]

## 3. CollectionService Tags & Attributes
- `AnomalyNode`: Núcleos en cráter (`NodeId`, `AnomalyId`, `Rarity`, `ExpiresAt`)
- `ContainmentCapsule`: Cápsulas (`StationIndex`, `CapsuleIndex`, `OwnerUserId`, `AnomalyId`, `Mutation`, `CashPerSec`, `BrokenUntil`)
- `EscapedAnomaly`: Anomalía fugada (`EscapeId`, `AnomalyId`, `Mutation`, `ValuePerSec`, `ExpiresAt`)

## 4. Monetización (IDs pendientes de crear en Fase 3 vía Open Cloud)
- Gamepasses: `AutoCollect` (0), `DoubleCapsules` (0), `MutationRadar` (0), `StabilizerShield` (0)
- DevProducts: `EmergencyStabilize` (0), `QuantumStormGlobal` (0), `InstantCashBoost` (0)
