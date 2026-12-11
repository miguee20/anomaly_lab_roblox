---
name: blender-roblox-asset-prep
description: >-
  Usar al modelar, preparar o exportar assets 3D en Blender MCP para importarlos a Roblox Studio en Anomaly Lab.
---

# Preparación de Assets Blender -> Roblox

## Presupuesto y Escala
- **Triángulos:** Mantener cada asset por debajo de **4,000 triángulos** (ideal 500–2,500 para props modulares).
- **Escala:** Trabajar con 1 unidad de Blender = 1 stud (referencia: avatar Roblox R15 ≈ 5 studs de alto).
- **Origen:** Colocar el origen `(0, 0, 0)` centrado en X/Y y exactamente en la **base inferior** (`Z = 0` en Blender / `Y = 0` en Roblox) para evitar que flote o se entierre al posicionar por código.

## Topología y Piezas Separadas
- Aplicar transformaciones (`Object > Apply > Rotation & Scale`) antes de exportar.
- Recalcular normales hacia afuera (`Shift+N` en Edit Mode) y eliminar vértices duplicados.
- Separar y nombrar mallas por función para animarlas o romperlas en Roblox (ej.: `BasePedestal`, `GlassCylinder`, `TopCap`, `CoreAnomaly`).
- Evitar materiales complejos procedurales que no se exporten: usar colores base simples, Vertex Colors o texturas horneadas ligeras.

## Exportación e Importación a Studio
1. Exportar como `.glb` (glTF binario) o `.fbx` dentro de una carpeta de trabajo acordada (ej. `assets/models/`).
2. Cargar el skill `rbx-import-asset` de `Roblox_Studio` MCP para subir vía Open Cloud, insertar en Studio y verificar orientación, escala y `Anchored = true`.
