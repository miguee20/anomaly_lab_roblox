# roblox_game

Proyecto de juego en Roblox desarrollado con **Rojo**, **Luau**, **Roblox Studio MCP** y **Blender MCP**.

## Estructura
- `src/server/` — Lógica del servidor (`ServerScriptService/Server`)
- `src/client/` — Lógica del cliente y UI (`StarterPlayerScripts/Client`)
- `src/shared/` — Módulos compartidos (`ReplicatedStorage/Shared`)
- `docs/` — Contexto del proyecto, estudio de tendencias y diseño (GDD)
- `tools/` — Utilidades locales (incluye `blender_mcp_addon.py`)

## Primeros Pasos en el Workspace
1. Consulta [AGENTS.md](./AGENTS.md) y [docs/PROJECT_CONTEXT.md](./docs/PROJECT_CONTEXT.md).
2. Verifica que **Roblox Studio** esté abierto con el lugar `12112026_1` (`placeId: 138116710882762`) y el servidor MCP activo.
3. Para sincronizar scripts con Rojo manualmente:
   ```powershell
   rojo serve
   ```
