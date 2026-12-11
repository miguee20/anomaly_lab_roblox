# AGENTS.md — Contexto y Reglas del Proyecto `roblox_game`

## Idioma y Estilo
- Comunícate con el usuario en **español** (claro, práctico y directo).
- Mantén el código Luau limpio, modular y compatible con la estructura de **Rojo** (`src/shared`, `src/server`, `src/client`).

## Objetivo del Proyecto
- Desarrollar un juego de **Roblox** simple, fácil de entender en pocos segundos (jugabilidad accesible con clicks/móvil+PC) y diseñado para monetizar bien con **Robux** (Gamepasses + Developer Products sociales/de servidor).
- La idea es que la IA construya y pruebe la mayor parte de forma autónoma usando los servidores MCP conectados y herramientas locales.

## Entorno ya Configurado en este Equipo (Windows)
- **Carpeta del proyecto / Git:** `C:\Users\migue\Desktop\roblox_game` (rama `main`).
  - Nota: Falta configurar `git config user.name` y `user.email` (y enlazar remoto de GitHub si el usuario quiere subir commits).
- **Herramientas instaladas y verificadas en PATH:**
  - Python `3.12.10` (`C:\Users\migue\AppData\Local\Programs\Python\Python312\python.exe`)
  - `uv` / `uvx` `0.13.14`
  - Rokit `1.2.0` y Rojo `7.7.1` (`rokit.toml` + `default.project.json`)
  - Blender `5.3.1` (addon `blender_mcp_addon` instalado y activado en preferencias de usuario)
  - Windows Smart App Control ya fue desactivado por el usuario para permitir `rojo.exe`, `Blender` y `Roblox Studio`.
- **MCPs configurados en `C:\Users\migue\.gemini\config\mcp_config.json`:**
  - `Roblox_Studio`: usa `%LOCALAPPDATA%\Roblox\mcp.bat`
  - `blender`: usa `uvx mcp-for-blender` (requiere abrir Blender y activar el servidor en el panel `N` → BlenderMCP cuando se necesite).
- **Lugar de Roblox Studio vinculado:**
  - Nombre: `Lugar de 14MiGuElsS: 12112026_1`
  - `placeId`: `138116710882762`
  - `universeId`: `10784543623`

## Reglas Técnicas para Trabajar en Roblox
1. Antes de diseñar sistemas o escribir APIs de Roblox, consulta `list_roblox_skills` y `get_best_practices` del MCP `Roblox_Studio`.
2. Antes de editar el Place en vivo, verifica la instancia activa con `list_roblox_studios`.
3. Toda lógica nueva debe vivir organizada en `src/` bajo `default.project.json` (y sincronizarse/probarse en Studio mediante MCP o Rojo).
4. Para pruebas autónomas: usa `start_stop_play` y `get_console_output` para detectar y corregir errores de runtime antes de dar una tarea por terminada.

## Estado Actual y Próximo Paso Inmediato
- **Completado:**
  - Entorno completo instalado, `Roblox_Studio` MCP conectado en vivo, proyecto Git/Rojo inicializado.
  - Estudio de tendencias completado y idea elegida: **Anomaly Lab (Laboratorio de Anomalías)**.
  - Reglas de desarrollo activas en `.agents/rules/roblox-dev-rules.md` y 3 skills ligeros instalados en `.agents/skills/` (`roblox-luau-architect`, `blender-roblox-asset-prep`, `mcp-smoke-tester`).
  - Mapa vivo creado en `ARCHITECTURE.md` (≤ 60 líneas) y diseño corto en `docs/GDD.md`.
- **Siguiente paso inmediato:**
  1. Construir el primer bloque del MVP: `src/shared/Config/AnomalyConfig.luau` + `src/shared/Net/Remotes.luau` (y validar).
  2. Continuar módulo por módulo con `DataService`, mapa base en Studio, bucle central y monetización Open Cloud.
