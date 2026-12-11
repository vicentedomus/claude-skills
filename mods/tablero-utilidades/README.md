# tablero-utilidades

Mod de Claude Code: un panel **«Tablero»** al lado del chat (app de escritorio) con dos secciones.

- **Plan** — el *ledger* del plan en curso, como línea de tiempo: un punto por paso (verde hecho, color de Claude en
  curso, gris pendiente), los desvíos (`2a`, `2b`…) colgando de su paso, cuándo se cerró cada uno y con qué evidencia,
  y una **bitácora** con los últimos eventos. Claude lo lleva con la herramienta `ledger` en vez de re-publicar el
  checklist en el chat.
- **Issues sin revisar** — los Issues abiertos con label `triage` del repo en el que corre la sesión (sale del
  `git remote`), con su antigüedad (ámbar a partir de 30 días). Se refresca cada 10 min y con «Actualizar».

Diseño: variante C («Línea») + bitácora de la A, elegidas el 2026-12-11; maqueta en [`diseno/`](diseno/).

## Instalar

Desde una shell:

```bash
claude plugin marketplace add vicentedomus/claude-skills
claude plugin install tablero-utilidades@vicentedomus
```

En las sesiones de **Claude Code en la nube** ni `.claude/settings.json` (`enabledPlugins`/`extraKnownMarketplaces`)
ni una carpeta en `.claude/skills/` cargan un mod (probado el 2026-12-11). Lo que sí funciona es el **setup script
del entorno**, que corre antes de que arranque Claude (claude.ai → Code → entorno → Setup script):

```bash
if command -v claude >/dev/null; then
  claude plugin marketplace add vicentedomus/claude-skills >/dev/null 2>&1
  claude plugin install tablero-utilidades@vicentedomus >/dev/null 2>&1
fi
true
```
En la app de escritorio: **+** junto al cuadro de texto → Plugins → Add marketplace (`vicentedomus/claude-skills`) →
Add plugin.

Abrir el panel: `/tablero` (se abre solo al conectar la app y cada vez que el plan avanza).

## Herramienta `ledger` (la usa Claude)

| Acción | Campos | Qué hace |
|---|---|---|
| `crear` | `titulo`, `pasos[]` | Plan nuevo; el paso 1 queda en curso |
| `completar` | `paso`, `texto` (evidencia corta) | Lo marca hecho y pasa solo al siguiente; no deja cerrar un paso con desvíos pendientes |
| `desvio` | `paso` (de primer nivel), `texto` | Crea `2a`, `2b`… y lo deja en curso |
| `activar` | `paso` | Mueve el «en curso» |
| `cerrar` | `texto` (motivo, si quedan pendientes) | Cierra el plan |
| `ver` | — | Devuelve el checklist |

Mientras hay un plan abierto, cada mensaje del usuario lleva una línea de contexto («Plan X: 3/7 hechos, en curso 3b…»)
para que Claude no se pierda tras un resumen de la conversación. Va junto al mensaje, no en el system prompt (cambiarlo
invalidaría la caché de toda la conversación).

## Dónde guarda

- El plan vive en `$.state` del mod **y** en `~/.claude/tablero-utilidades/<sesión>.json`: `$.state` (y `$.store`)
  se pierden si Claude se reinicia, cosa que en la nube pasa sola. Al arrancar lo restaura del archivo.
- Issues: `gh api` con la sesión de `gh`; sin `gh`, la API pública de GitHub (solo repos públicos). Sin ninguno, el panel
  dice «Sin acceso a GitHub».

## Límites conocidos

- **El teléfono no dibuja el panel** (probado 2026-12-11). Si la única app conectada es el teléfono, el mod le pide a
  Claude que muestre el checklist en el chat.
- La terminal y los editores sí lo dibujan, pero el diseño se hizo para la app de escritorio.

## Desarrollo

```bash
claude plugin validate mods/tablero-utilidades
claude plugin test mods/tablero-utilidades
```

`tsc -p mods/tablero-utilidades` funciona cuando el engine ya cargó el mod una vez (escribe `.claude-plugin/types/`).
