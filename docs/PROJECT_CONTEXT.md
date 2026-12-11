# Contexto Inicial del Proyecto (`roblox_game`)

Este documento resume todo lo acordado y configurado en la sesión inicial para poder retomar el trabajo sin perder contexto desde el workspace `C:\Users\migue\Desktop\roblox_game`.

## 1. Visión del Usuario
- Crear un juego en Roblox impulsado principalmente con IA (Antigravity + MCPs de Roblox Studio y Blender).
- Que sea **simple y directo** para el jugador (fácil de entender, basado en clicks o acciones rápidas), **original pero realista** en alcance.
- Enfocado en **retención y monetización con Robux** (Gamepasses de conveniencia/multiplicadores + Developer Products repetibles o de impacto social en el servidor).

## 2. Ideas Preliminares Propuestas (pendientes de estudio de tendencias)
1. **Fábrica / Máquina de Anomalías (*Click & Unbox Tycoon*):** Híbrido RNG + Tycoon visual con fusión de objetos y suertes de servidor.
2. **Escalada / Torre de Riesgo en Vivo (*One-Click Chaos Climb*):** Competencia social en tiempo real con eventos aleatorios, revivir con Robux y eventos de troleo/caos global.
3. **Destruye el Cubo / Planeta (*Layer Breaker*):** Minería/demolición satisfactoria cooperativa con mejoras, drones y bombas instantáneas por Robux.
4. **Puesto Caótico de Un Click (*Weird Shop Simulator*):** Atender NPCs con combos rápidos y automatización progresiva.

*Nota:* Antes de elegir una, el usuario pidió hacer un **mini estudio de tendencias actuales en Roblox** para validar qué mecánicas simples están funcionando mejor ahora mismo.

## 3. Estado del Entorno y Herramientas
- **Git:** Repositorio inicializado en rama `main`. Pendiente configurar `user.name` / `user.email` y hacer el primer commit.
- **Rojo:** Configurado en `rokit.toml` (`rojo-rbx/rojo@7.7.1`) y `default.project.json` (`ReplicatedStorage/Shared`, `ServerScriptService/Server`, `StarterPlayerScripts/Client`).
  - *Nota pendiente menor:* `rojo plugin install` pidió que Studio guardara sus claves de registro tras el primer cierre; cuando se requiera sincronización bidireccional por Rojo, volver a correr `rojo plugin install` o usar directo el MCP de `Roblox_Studio`.
- **Roblox Studio MCP:** Probado y conectado en vivo a `Lugar de 14MiGuElsS: 12112026_1` (`placeId: 138116710882762`, `universeId: 10784543623`).
- **Blender + Blender MCP:** `Blender 5.3.1` instalado, addon `blender_mcp_addon` instalado y activado en preferencias, y `blender` configurado en `mcp_config.json` con `uvx mcp-for-blender`.
- **Archivo auxiliar guardado:** `tools/blender_mcp_addon.py`.

## 4. Hoja de Ruta
- [x] Fase 0: Instalar herramientas (Python 3.12, `uv`, Rokit, Rojo, Blender, Roblox Studio) y conectar MCPs.
- [ ] Fase 1: Mini estudio de tendencias actuales en Roblox + elección de idea + GDD de 1 página.
- [ ] Fase 2: Implementación autónoma del MVP (economía, UI PC/móvil, DataStores, Gamepasses/DevProducts, efectos).
- [ ] Fase 3: Assets 3D (Blender MCP / Meshy), pruebas de consola/Playtest en Studio MCP, configuración de IDs en Creator Dashboard y commit final a Git.
