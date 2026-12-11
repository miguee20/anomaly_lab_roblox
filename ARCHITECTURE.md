# ARCHITECTURE.md — Anomaly Lab (Mapa Vivo, máx. 60 líneas)

## 1. Módulos Rojo (`default.project.json`)
- `src/shared/` -> `ReplicatedStorage.Shared`
  - `init.luau` [activo]
  - `Config/AnomalyConfig.luau` [activo] — 8 anomalías, 6 cápsulas, mejoras, rebirths, índice y audio
  - `Config/MonetizationConfig.luau` [activo] — Catálogo Gamepasses / DevProducts (4 + 3)
  - `Net/Remotes.luau` [activo] — Registro único de `RemoteEvents` (15 eventos)
- `src/server/` -> `ServerScriptService.Server`
  - `init.server.luau` [activo] — Arranque de servicios, spawn en estación y `CarryOrb`
  - `Services/DataService.luau` [activo] — `DataStore` (`User_<UserId>`), cápsulas, mejoras, rebirths e índice
  - `Services/LabMapService.luau` [activo] — Isla, iluminación, reactor, 4 estaciones x 6 cápsulas y pads
  - `Services/AnomalySpawnService.luau` [activo] — Nodos con `OrbitalRing`, `CarryOrb` y descubrimientos
  - `Services/EscapeService.luau` [activo] — Fugas de 20s, alarma global y minijuego de captura
  - `Services/CapsuleService.luau` [activo] — Desbloqueo, mejoras (`Stability`, `Speed`), rebirth e ingresos
  - `Services/MonetizationService.luau` [activo] — `ProcessReceipt`, Gamepasses, AutoCollect y Tormenta
- `src/client/` -> `StarterPlayer.StarterPlayerScripts.Client`
  - `init.client.luau` [activo] — Arranque de los 5 controladores cliente
  - `Controllers/AudioController.luau` [activo] — `AudioPlayer` + `Wire` + `AudioDeviceOutput` (5 SFX)
  - `Controllers/WorldAnimController.luau` [activo] — Animación de `SpinningDecor`, núcleos y popups 3D
  - `Controllers/GuideController.luau` [activo] — `FtueGuideBeam` dinámico hasta desbloquear Cápsula #2
  - `Controllers/HudController.luau` [activo] — HUD chunky, `ShopPanel`, `IndexPanel`, `RebirthPanel` y minijuego
  - `Controllers/CapsuleVisualController.luau` [activo] — Tweens y partículas en sobrecarga/ruptura

## 2. RemoteEvents (`ReplicatedStorage/Remotes`)
- Fase 1: `CaptureAnomaly`, `DepositAnomaly`, `CollectCash`, `PlayerDataSync`
- Fase 2: `OverloadCapsule`, `AnomalyEscaped`, `CaptureEscaped`, `CapsuleEffect`
- Fase 3: `RequestPurchase`, `ServerEventState`, `EmergencyStabilize`
- Fase 4: `BuyUpgrade`, `UnlockCapsule`, `TriggerRebirth`, `PlayFeedback`

## 3. CollectionService Tags & Progresión
- Tags: `AnomalyNode`, `ContainmentCapsule`, `EscapedAnomaly`, `SpinningDecor`, `CarryOrb`
- Progresión: Cápsulas `#1`..`#6`, mejoras (`Stability` Nv.10, `Speed` Nv.5), Rebirths (`x2+`), Índice (`+5%`/entrada)
- Blender GLB (`assets/models/`): `AnomalyCapsule.glb` (208 tris), `AnomalyCore.glb` (340 tris)

## 4. Monetización (IDs en `MonetizationConfig.luau`, pendientes de asignar)
- Gamepasses: `MutationRadar` (99 R$), `AutoCollect` (149 R$), `DoubleCapsules` (249 R$), `StabilizerShield` (299 R$)
- DevProducts: `EmergencyStabilize` (39 R$), `InstantCashBoost` (79 R$), `QuantumStormGlobal` (149 R$)
