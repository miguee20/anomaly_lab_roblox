# GDD Corto — Anomaly Lab (Laboratorio de Anomalías)

## 1. Concepto y Gancho (Se entiende en 10 segundos)
Eres científico en una estación modular alrededor de un **cráter inestable**. Capturas núcleos de anomalías, los encierras en cápsulas de contención para generar dinero por segundo y decides si cobrar seguro o **Sobrecargar** tu cápsula para mutarla a variantes ultra raras... con riesgo de que el cristal explote y la anomalía escape por el servidor para que cualquiera la atrape.

## 2. Bucle Principal de 30 Segundos
1. **Capturar (0–8s):** Vas al cráter central y tomas un núcleo (`ProximityPrompt` / click móvil+PC).
2. **Contener y Cobrar (8–15s):** Lo depositas en una cápsula de tu estación; empieza a generar `$` por segundo.
3. **Decisión de Riesgo — Sobrecargar (15–25s):** Puedes pulsar **Sobrecargar** para subir el nivel de mutación y multiplicar ganancias (`x1 -> x2 -> x4 -> x8 -> x15`):
   - **Éxito:** Mutación visual nueva (*Estable*, *Plasma*, *Glitch*, *Abismo*, *Dorado*) con partículas y mayor ingreso/s.
   - **Ruptura:** El cristal estalla, suena una alarma en todo el laboratorio y la anomalía sale rebotando por el mapa durante **20 segundos**. Cualquier jugador del servidor puede correr y capturarla.
4. **Reinvertir (25–30s):** Con lo cobrado mejoras la estabilidad de tus cápsulas, desbloqueas más slots o compras escudos de contención.

## 3. Progresión y Retención (Solo y en Servidor)
- **Arranque en frío resuelto:** Con 1 jugador el bucle de capturar + sobrecargar + coleccionar mutaciones funciona completo; con varios jugadores las fugas crean caos social y competencia.
- **Metas a mediano plazo:** Desbloquear 4 alas de laboratorio (hasta 8 cápsulas base), mejorar Tier de contención (reduce riesgo de ruptura) y completar el **Índice de Mutaciones**.
- **Retención diaria:** Ganancias offline (cap de 4 horas al 50%), racha de conexión diaria y Top del servidor por "Anomalía más valiosa".

## 4. Monetización Sostenible (Sin cajas de azar pagadas con Robux)
Todo lo comprado con Robux aporta comodidad, rescate en momentos de tensión o eventos sociales para el servidor (100% compatible con `PolicyService` global):

### Gamepasses (Permanentes — ~60% ingresos esperados)
| Producto | Precio Sugerido | Efecto |
| :--- | :--- | :--- |
| `MutationRadar` | 99 R$ | Muestra aura y rareza exacta de núcleos en el cráter antes de recogerlos |
| `AutoCollect` | 149 R$ | Recolecta automáticamente el efectivo de tus cápsulas cada segundo |
| `DoubleCapsules` | 249 R$ | Duplica la capacidad de transporte y desbloquea +2 cápsulas VIP |
| `StabilizerShield` | 299 R$ | Reduce un 35% la probabilidad de ruptura en cada sobrecarga |

### Developer Products (Consumibles / Sociales — ~40% ingresos esperados)
| Producto | Precio Sugerido | Efecto |
| :--- | :--- | :--- |
| `EmergencyStabilize` | 39 R$ | Ventana de rescate de 4s cuando una anomalía rara está por explotar (salva la mutación) |
| `InstantCashBoost` | 79 R$ | x2 ingresos totales durante 15 minutos (acumulable en tiempo) |
| `QuantumStormGlobal` | 149 R$ | Invoca una Tormenta Cuántica en todo el servidor (5 min, x3 mutaciones raras + anuncio con tu nombre) |

## 5. Alcance del MVP (Construcción por Módulos)
1. Config compartida (`AnomalyConfig`, `MonetizationConfig`) + `Remotes`.
2. `DataService` (`UserId` + auto-save + offline earnings básico).
3. Mapa base en Studio (cráter central + 4 estaciones con 4 cápsulas iniciales c/u).
4. `AnomalySpawnService` + `CapsuleService` (captura, ingreso/s, sobrecarga y fuga de 20s).
5. `HudController` + `CapsuleVisualController` (UI PC/móvil, alertas y feedback visual/sonoro).
6. `MonetizationService` + creación de productos vía Open Cloud + smoke test completo.
