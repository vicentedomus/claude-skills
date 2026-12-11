# claude-skills

Skills compartidos de Claude Code (ver [`CLAUDE.md`](CLAUDE.md) para convenciones).

## Skills

| Skill | Qué hace |
|-------|----------|
| [battlemap](battlemap/) | Genera battlemaps top-down para D&D/TTRPG con Gemini Image (prompt engineering + edición iterativa); fallback por API directo (`scripts/gen-image.sh`) si el MCP no está; integración opcional con QuestKeep |
| [dnd-compendium](dnd-compendium/) | Hace crecer el compendio de referencia D&D (grafo graphify persistente) por dos carriles: lore de libros fusionado por entidad canónica y NPC cards de aventuras tejidas a sus lugares y facciones — la "musa" de inspiración, separada del mundo de campaña — **requiere la skill `graphify` al lado + un clon de `questkeep` (renderers del ETL); el grafo vive en `questkeep/compendium/`** |
| [dnd-worldbuilder](dnd-worldbuilder/) | Genera y mejora entidades narrativas de campañas D&D (NPCs, ciudades, lugares, quests, combates, items) con principios profesionales + framework Encounter Axis — **consulta `dnd-compendium` (la musa) como primera fuente de inspiración (Paso 0.5) si está disponible**, y para ciudades, establecimientos, lugares y combates propone **mapas existentes** (VTT de la campaña o catálogo del compendio) antes de generar uno |
| [dream](dream/) | Consolidación de memoria estilo "auto-dream": escanea transcripciones de sesiones y fusiona learnings en archivos de memoria persistentes |
| [garantias-deck](garantias-deck/) | Genera el deck HTML+PDF del estado de garantías ABIERTAS de Domus para la junta operativa, con datos en vivo de Supabase |
| [graphify](graphify/) | Convierte cualquier carpeta (código, docs, papers, imágenes) en un grafo de conocimiento con detección de comunidades + audit trail → HTML interactivo, JSON (GraphRAG) y reporte — **requiere el paquete Python `graphifyy` (PyPI), que el SKILL.md auto-instala vía `pip` (necesita egress a PyPI)** |
| [halo-post-session](halo-post-session/) | Actualiza las BDs de la campaña D&D Halo después de una sesión jugada (NPCs conocidos, quests avanzadas, items obtenidos) |
| [halo-session-prep](halo-session-prep/) | Prepara fichas de sesión para la campaña D&D Halo y las guarda en Supabase — **requiere `dnd-worldbuilder` al lado; consulta `dnd-compendium` (la musa) primero para todo elemento nuevo; escribe el plan como árbol de bloques del Planeador modular según `oneshot/references/plantilla-arbol.md`** |
| [huashu-design](huashu-design/) | 花叔Design: hi-fi prototyping en HTML con principios anti-AI-slop (mockups, animaciones, decks, demos, app prototypes) |
| [huashu-max](huashu-max/) | Runbook del combo huashu-design + ui-ux-pro-max (solo con invocación explícita: "huashu max"): huashu decide cómo se ve (dirección, assets reales de marca, anti-slop) y ui-ux-pro-max garantiza accesibilidad y reglas por stack; fases con checkpoint en modo **mostrar** (deck/prototipo/animación) o **construir** (mockup → código de producción), un solo `brand-spec.md` como fuente de verdad, sin marca de agua y con convenciones en español — **requiere `huashu-design` y `ui-ux-pro-max` al lado** |
| [notebooklm](notebooklm/) | API completa de Google NotebookLM (crear notebooks, agregar fuentes, generar podcasts/videos/quizzes/mapas mentales y descargar en varios formatos, incluidas cosas fuera del web UI) — **vendorizada de [`teng-lin/notebooklm-py`](https://github.com/teng-lin/notebooklm-py) vía `npx skills add` (pineada en `skills-lock.json`) con una sección `repo-local` propia**; envuelve el paquete PyPI `notebooklm-py` (auto-install `uv`/`pip`, necesita egress a Google). Auth: `notebooklm login` (desktop, primaria) o `NOTEBOOKLM_AUTH_JSON`/base64 en `.env` (Claude Code web headless, probado). Se activa con `/notebooklm` |
| [oneshot](oneshot/) | Arma una one-shot de D&D lista para dirigir en QuestKeep por dos carriles —adaptar una aventura publicada (`data/books/`) o inventar una original con el compendio como musa y **reskin**— y la entrega como **plan modular** (árbol de bloques del Planeador, spec 007), no como página. Pipeline de nueve pasos con el reloj y el presupuesto como chequeos tempranos — **requiere un clon de `questkeep`** (manuales `docs/lazy-dm-manual.md` y `docs/flee-mortals-manual.md`, datos `data/5e/`, compendio) **+ el MCP de Supabase**; el carril B se apoya en `dnd-worldbuilder` para nombres y mundo |
| [patch-notes-animadas](patch-notes-animadas/) | Convierte PRs mergeados en "patch notes" animadas para usuarios no técnicos: MP4 corto (WhatsApp) y/o artifact con URL permanente, siempre sobre **capturas de la UI real** tomadas con Playwright (nunca UI redibujada). Repo-agnóstica: detecta la paleta del `:root` del proyecto y descubre cómo arrancarlo (harness E2E → dev server → deploy); pregunta **móvil o desktop**, que cambia viewport, formato y guion — **requiere la skill `huashu-design` al lado** (aporta la gramática de movimiento y sus pitfalls). Usa el `ffmpeg` del sistema y solo instala `ffmpeg-static` si falta |
| [resultados-proveedores](resultados-proveedores/) | Genera el deck mensual "Análisis de Resultados" por proveedor de garantías de Domus, con datos en vivo de Supabase |
| [speckit-with-superpowers](speckit-with-superpowers/) | Runbook que dispara el flujo **spec-driven** del combo spec-kit + superpowers cableado en el repo: conduce las fases-compuerta (`specify → plan → tasks`) con checkpoint por artefacto, **agrupa las tareas en rondas** (una ronda = un PR, tabla validada con `scripts/validar-rondas.sh` y estado en `specs/NNN/rondas.md`) y las ejecuta en modo **manual** (PR a `main` por ronda, con aprobación) o **automode** (rondas de corrido sobre una rama de integración, decisiones registradas y Gran merge con aprobación), más un modo **fast** para cambios chicos (un `fast.md`, un checkpoint, un PR, escala al completo si crece); TDD/verificación/review por ronda vía el weave de la constitución — **complementa el combo vendorizado en [`speckit-combo/`](speckit-combo/) + su hook `sync-speckit.sh`** |
| [supabase-health](supabase-health/) | Monitoreo proactivo de salud del Supabase de Domus (CPU/IO/disco/RAM/queries) con alerta a WhatsApp vía n8n |
| [tareas-deck](tareas-deck/) | Genera el deck HTML+PDF de focos de atraso de tareas de obra de un desarrollo Domus (default Adara) |
| [test-web](test-web/) | Tests E2E con Playwright para verificar cambios de frontend en el navegador (repo-agnóstico); tests **siempre efímeros** (crear→correr→borrar, nunca se guardan), lo único que persiste son **gotchas en dos niveles** (generales en `references/gotchas.md`; repo-específicos en `tests/QA-NOTES.md` del repo consumidor) — **trae el helper `playwright.remote-env.ts` para correr detrás del proxy de Claude Code on the web (CDN/backend reales, login E2E)** |
| [ui-ux-pro-max](ui-ux-pro-max/) | Design intelligence: 67 estilos, 96 paletas, 57 font pairings, 99 UX guidelines, 25 chart types, 13 stacks |

## `mods/`

Mods de Claude Code: cambian la propia interfaz de Claude (paneles, herramientas, hooks del engine). Cada uno es un
plugin con `.claude-plugin/plugin.json` + `hooks/` (módulo TypeScript), y este repo es su **marketplace**
([`.claude-plugin/marketplace.json`](.claude-plugin/marketplace.json)).

| Mod | Qué hace |
|-----|----------|
| [tablero-utilidades](mods/tablero-utilidades/) | Panel «Tablero» al lado del chat (app de escritorio): el **ledger del plan** en curso como línea de tiempo con evidencia y bitácora (Claude lo lleva con la herramienta `ledger` en vez de re-publicar el checklist en el chat) + los **Issues con `triage`** del repo. El teléfono no dibuja paneles: ahí el checklist vuelve al chat |

Instalar en tu computadora (una vez, queda para todos los repos):

```bash
claude plugin marketplace add vicentedomus/claude-skills
claude plugin install <mod>@vicentedomus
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

## `hooks/`

Hooks de shell compartidos y fuente de verdad central. Otros repos los
sincronizan desde aquí vía su propio `sync-hooks.sh` (que descarga cada hook
desde `https://raw.githubusercontent.com/vicentedomus/claude-skills/main/hooks/<archivo>.sh`).

> **Requisito de entorno (clave en Claude Code on the web): la sesión debe
> rootear en el repo, no en un padre.** Claude Code carga los hooks de
> `.claude/settings.json` solo desde `$CLAUDE_PROJECT_DIR` (el repo rooteado). Si
> el entorno rootea en un **padre multi-repo** (p. ej. `/home/user` con varios
> repos al lado), esos repos entran como *additional directories*: se carga su
> `CLAUDE.md` pero **no sus hooks** → los SessionStart **no disparan** (ni sync ni
> ponytail). Diagnóstico: revisa `.claude/.hooks.log`; si no existe, el hook no
> corrió. Fix: rootear el environment en el repo. (Para trabajo cruzado entre
> repos, ese entorno multi-repo sirve, pero ahí los hooks per-repo no corren.)

| Hook | Qué hace |
|------|----------|
| [`sync-skills.sh`](hooks/sync-skills.sh) | **Template repo-agnóstico.** SessionStart hook que materializa en `.claude/skills/` las skills listadas en `.claude/skills.txt`, bajándolas de este repo. `git clone` vía relay (con reintento) primero, tarball de codeload como fallback de nube, `raw` SKILL.md como último recurso. Ver el cableado abajo. |
| [`sync-upstream-skills.sh`](hooks/sync-upstream-skills.sh) | **Template repo-agnóstico.** SessionStart hook que materializa en `.claude/skills/` skills de repos de **terceros** con layout `skills/*/` ([`obra/Superpowers`](https://github.com/obra/Superpowers), [`DietrichGebert/ponytail`](https://github.com/DietrichGebert/ponytail), [`precious112/demo-director`](https://github.com/precious112/demo-director), …) vía `git clone` con fallback a tarball de codeload (solo nube; en local, plugins nativos). Manejado por `.claude/upstream-skills.txt`: **doble whitelist** — qué repos clonar y qué skills de cada uno. Nombres planos, sin inyección agresiva. Ver el cableado abajo. |
| [`ponytail-mode.sh`](hooks/ponytail-mode.sh) | **Template repo-agnóstico.** Un solo script en TRES eventos (SessionStart/UserPromptSubmit/SubagentStart) que mantiene el "modo ponytail" **siempre activo**, como plantea el SKILL.md de [`DietrichGebert/ponytail`](https://github.com/DietrichGebert/ponytail) (MIT): inyecta el *ladder* como contexto persistente, conmuta con `/ponytail lite\|full\|ultra\|off` y apaga con "stop ponytail". Bash puro (sin node, sin código de terceros por prompt); lee el ladder de la skill `ponytail` si está sincronizada, o de un fallback embebido. Ver el cableado abajo. |
| [`pr-summary-on-merge.sh`](hooks/pr-summary-on-merge.sh) | **Template repo-agnóstico.** PostToolUse hook (matchers `mcp__github__merge_pull_request` **y `Bash`**: en Claude Code on the web no hay MCP de GitHub y el merge va por `gh api -X PUT …/pulls/N/merge`) que, al mergear un PR, le recuerda a Claude reescribir título+cuerpo de ese PR con el formato estándar de resumen. No escribe el resumen, solo inyecta la instrucción con el `#NNN` resuelto. Opcional: con `PR_SUMMARY_OWNER_EMAIL` avisa si el commit que quedó en `main` no lo firma el dueño (Vercel Hobby). Asserts en `pr-summary-on-merge.check.sh`. Ver el cableado abajo. |
| [`sync-speckit.sh`](hooks/sync-speckit.sh) | **Template repo-agnóstico.** SessionStart hook que materializa el **combo spec-kit vendorizado** ([`speckit-combo/`](speckit-combo/): [github/spec-kit](https://github.com/github/spec-kit) pineado + weave con superpowers) — skills `speckit-*` + scaffold `.specify/`. Mismo transporte (git clone→codeload). **Partición durable/regenerable:** el core se refresca siempre; `.specify/memory/constitution.md` y `specs/` no se pisan (contenido del proyecto). Knob per-repo `.claude/speckit.txt`. Ver el cableado abajo. |

## Cableado del sync de skills en cualquier repo

Para que un repo consumidor cargue skills de aquí en cada sesión (incluido
Claude Code on the web, donde el contenedor se re-clona limpio cada vez), se
cablea un SessionStart hook. Cinco pasos:

**1. Copia el template del hook** a `.claude/hooks/sync-skills.sh` y dale el bit
ejecutable:

```bash
mkdir -p .claude/hooks
curl -sSL https://raw.githubusercontent.com/vicentedomus/claude-skills/main/hooks/sync-skills.sh \
  -o .claude/hooks/sync-skills.sh
chmod +x .claude/hooks/sync-skills.sh
```

**2. Declara qué skills quieres** en `.claude/skills.txt` (whitelist; una por
línea, `#` para comentarios). Es el ÚNICO knob per-repo: lo que no esté listado
no se materializa en disco → no carga en contexto.

```
# .claude/skills.txt
test-web
ui-ux-pro-max
```

**3. Regístralo como SessionStart** en `.claude/settings.json` (comiteado, no en
`settings.local.json` — en la web solo lo versionado sobrevive entre sesiones):

```json
{
  "hooks": {
    "SessionStart": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "\"$CLAUDE_PROJECT_DIR/.claude/hooks/sync-skills.sh\"",
            "statusMessage": "Sincronizando skills desde claude-skills..."
          }
        ]
      }
    ]
  }
}
```

**4. Ignora las skills materializadas** — no se comitean, se regeneran cada
sesión. En `.gitignore`:

```
.claude/skills/
```

**5. (Opcional) Comitea el hook y el whitelist**, y abre PR. En la siguiente
sesión web el hook corre solo y deja las skills disponibles (emite
`reloadSkills:true`, así cargan en ESA misma sesión).

### Transporte: `git clone` primero, codeload de fallback, `raw` último recurso

La política de red **varía entre entornos de Claude Code on the web** y la premisa
vieja ("el relay git da 403, codeload pasa") quedó **invertida** en varios: se
observó que el **relay git autoriza el clone** (incluso repos ajenos) mientras
`codeload.github.com` da **403 host-wide** (hasta para tu propio `claude-skills`).
Por eso el hook usa **triple cascada**:

1. **`git clone` (shallow) vía el relay, con reintento** — trae el árbol completo
   con `scripts/`/`references/` (preservados vía `cp -a`). El reintento cubre el
   *flake* transitorio del relay en el cold-start de la sesión.
2. **Fallback de nube: tarball de `codeload.github.com`** — para entornos donde el
   relay sí esté scopeado y codeload pase.
3. **Último recurso: cada `SKILL.md` por `curl` a `raw.githubusercontent.com`**
   (sin assets), para que la skill siga cargando aunque 1 y 2 fallen.

> **Requisito**: el repo de skills debe ser **público** (el tarball de codeload y
> el fallback de raw.github van sin auth). Cambia `OWNER`/`REPO`/`REF` arriba del
> hook si lo sirves desde otro repo.

## Cableado de skills upstream (terceros, con whitelist) en cualquier repo

Para cargar skills de repos **de terceros** con layout `skills/*/` (Superpowers,
ponytail, …) en cada sesión de la nube. Un solo SessionStart hook genérico
manejado por `.claude/upstream-skills.txt`, que es **doble whitelist**: qué repos
clonar y qué skills de cada uno. Se cablea **en paralelo** a `sync-skills.sh` (el
de nuestro propio repo). Cuatro pasos:

**1. Copia el template del hook** a `.claude/hooks/sync-upstream-skills.sh` y dale
el bit ejecutable:

```bash
mkdir -p .claude/hooks
curl -sSL https://raw.githubusercontent.com/vicentedomus/claude-skills/main/hooks/sync-upstream-skills.sh \
  -o .claude/hooks/sync-upstream-skills.sh
chmod +x .claude/hooks/sync-upstream-skills.sh
```

**2. Declara las fuentes** en `.claude/upstream-skills.txt`. Una línea por repo;
los nombres tras el repo son el whitelist de skills (sin nombres = todas). **Una
línea = "clona este repo"; sin línea = no se clona** (whitelist de repos):

```
# .claude/upstream-skills.txt
#   owner/repo[@ref]   [skill1 skill2 ...]
obra/Superpowers          brainstorming test-driven-development writing-skills
DietrichGebert/ponytail   ponytail ponytail-review
precious112/demo-director   demo-director
```

Si este repo solo quiere ponytail, deja **solo** su línea (Superpowers no se
menciona → no se baja). `@ref` opcional fija rama/tag/commit (sin él, `main`).

**Catálogo: fuentes que ya usamos, con su línea lista para pegar.** Copia la línea
(con su comentario, que le explica al siguiente qué hace ahí) en el
`.claude/upstream-skills.txt` del repo destino:

| Fuente | Para qué | Línea |
|---|---|---|
| [`obra/Superpowers`](https://github.com/obra/Superpowers) | Skills de **proceso** (brainstorming, TDD, planes, review…) | `obra/Superpowers` |
| [`DietrichGebert/ponytail`](https://github.com/DietrichGebert/ponytail) | Solución mínima; la skill alimenta a `ponytail-mode.sh` | `DietrichGebert/ponytail   ponytail ponytail-review` |
| [`supabase/agent-skills`](https://github.com/supabase/agent-skills) | Supabase oficial (Auth, RLS, Edge Functions) + Postgres | `supabase/agent-skills     supabase supabase-postgres-best-practices` |
| [`precious112/demo-director`](https://github.com/precious112/demo-director) | Films demo/promo con la UI **recreada** (ver nota abajo) | `precious112/demo-director   demo-director` |

Bloque de `demo-director` tal cual vive en graxvida (y desde vicentedomus/questkeep#620 en questkeep):

```
# demo-director: videos demo de producto (walkthrough con UI recreada / motion design),
# storyboard primero y render cuadro a cuadro con Playwright + ffmpeg. Sin pin: el pin por SHA cae
# al tarball de codeload, que da 403 en nuestros entornos.
# Los films viven en films/ (el scaffolder lo agrega al .gitignore). Ver claude-skills/README.md.
precious112/demo-director   demo-director
```

> **`demo-director`** ([precious112/demo-director](https://github.com/precious112/demo-director),
> MIT): dirige y renderiza videos demo de producto —walkthrough con la UI
> **recreada** en HTML, motion design o híbrido— con **storyboard primero**
> (`plan.json` → página de revisión → aprobación) y render cuadro a cuadro
> (Playwright + ffmpeg, 60 fps, 2x, H.264; 9:16/4:5/16:9 desde un solo script).
> - **Sin pin, a propósito.** Un `@<sha>` no lo acepta `git clone --branch` y cae
>   al tarball de codeload, que en nuestros entornos da **403** → la skill no se
>   materializa (verificado: `✗ … git clone (con reintento) y codeload fallaron`).
>   Sin `@ref` sigue a `main` por `git clone` y sí baja. Pinea solo a una rama o
>   tag (los acepta `--branch`), si upstream los publica.
> - **Requisitos para renderizar:** Node 18+, `ffmpeg` en el PATH (no trae
>   fallback tipo `ffmpeg-static`) y Playwright con chromium. El storyboard solo
>   necesita Node. **Probado en Claude Code on the web** (ejemplo Harbor: storyboard,
>   stills, master MP4 1080×1350 60 fps H.264, contact sheet, GIF; ~1.5 min el
>   master): funciona **enlazando el Playwright preinstalado del entorno** en el
>   `node_modules/` del film (`ln -s "$(dirname $(node -p "require.resolve('playwright/package.json')"))" node_modules/playwright`)
>   en vez de `npm install` + `npx playwright install`. Si se instala otra versión
>   de Playwright, lanza chromium con `executablePath: '/opt/pw-browsers/chromium'`.
> - Sus films viven en `films/` del repo destino y el scaffolder lo agrega al
>   `.gitignore` (los renders no se comitean).
> - **No confundir con [`patch-notes-animadas`](patch-notes-animadas/)**, que exige
>   capturas de la UI real para explicar PRs a usuarios no técnicos;
>   `demo-director` es para films de lanzamiento/promo.
> - En local, mejor el plugin nativo: `/plugin marketplace add precious112/demo-director`
>   y `/plugin install demo-director@demo-director`.

**3. Regístralo como SessionStart** en `.claude/settings.json` (comiteado). Si ya
tienes el bloque de `sync-skills.sh`, este es un **segundo** objeto en el array:

```json
{
  "hooks": {
    "SessionStart": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "\"$CLAUDE_PROJECT_DIR/.claude/hooks/sync-skills.sh\"",
            "statusMessage": "Sincronizando skills desde claude-skills...",
            "timeout": 300
          }
        ]
      },
      {
        "hooks": [
          {
            "type": "command",
            "command": "\"$CLAUDE_PROJECT_DIR/.claude/hooks/sync-upstream-skills.sh\"",
            "statusMessage": "Materializando skills upstream (tarball)...",
            "timeout": 300
          }
        ]
      }
    ]
  }
}
```

> **`timeout: 300`** en los hooks de sync: bajan tarballs por el proxy, y el
> default (~60s) puede cortarse a media descarga y abortar la cadena `SessionStart`
> (síntoma típico: unas skills sí, otras no, y los hooks siguientes no corren). El
> hook ya acota cada `curl` con `--max-time`, pero dale aire al hook igual.

> **Transporte (doble, resiliente a la política de red).** El hook intenta primero
> `git clone` vía el relay del entorno y, si falla, el tarball de
> `codeload.github.com`. La política de egress **varía entre entornos**: algunos
> autorizan el relay para repos **ajenos** (Superpowers/ponytail no están en el
> scope de la sesión) pero dan **403 en codeload**, y otros al revés. Probar ambos
> evita tener que reconfigurar la política de red del environment. Síntoma del bug
> que esto resuelve: `.hooks.log` con `materializadas 0 skills upstream` pese a que
> el resto del cableado (sync-skills propio, ponytail-mode) sí levantó.

**4. Ignora las skills materializadas** (lo comparte con `sync-skills.sh`; si aún
no está) y **comitea el hook + el `.txt`**:

```
.claude/skills/
```

En la siguiente sesión web el hook corre solo y deja las skills disponibles
(emite `reloadSkills:true`, así cargan en ESA misma sesión).

### Notas

- **Solo nube.** Corre únicamente con `CLAUDE_CODE_REMOTE=true`. En local conviene
  instalar los **plugins nativos** (la inyección agresiva del plugin sí aplica
  allí); el hook hace `skip`.
- **Doble whitelist en un archivo:** la lista de líneas decide los repos; los
  nombres por línea, las skills. Skill pedida que no existe en el repo → log a
  stderr y sigue (no rompe la sesión).
- **Rama `main` por defecto, pin por fuente** con `@ref` (posible drift si sigues
  `main`).
- **Colisión de nombres** entre fuentes (o con las de `sync-skills.sh`) → gana la
  última escrita; el orden del archivo manda.
- **Nombres planos** y **sin inyección agresiva**: quedan disponibles por su
  `description` y se encadenan por sus cross-referencias, pero no se fuerzan en
  cada mensaje. (Para el modo *always-on* de ponytail, ver la sección siguiente.)

## Cableado de ponytail always-on en cualquier repo

A diferencia de una skill "disponible" (opt-in, se activa al invocarla), esto
mantiene el **modo ponytail SIEMPRE ACTIVO** tal como plantea su SKILL.md: lazy
senior dev, *active every response*, default `full`, conmutable y con off-switch.
Lo logra una capa de hooks en bash que **inyecta el ladder como contexto** (mismo
canal `additionalContext` que el resto) — sin node, sin correr código de terceros
en cada prompt. Un solo script registrado en **tres** eventos. Cuatro pasos:

**1. Copia el template del hook** a `.claude/hooks/ponytail-mode.sh` y dale el bit
ejecutable:

```bash
mkdir -p .claude/hooks
curl -sSL https://raw.githubusercontent.com/vicentedomus/claude-skills/main/hooks/ponytail-mode.sh \
  -o .claude/hooks/ponytail-mode.sh
chmod +x .claude/hooks/ponytail-mode.sh
```

**2. Regístralo en `.claude/settings.json`** en **tres** eventos (el mismo script
ramifica por `hook_event_name`):

```json
{
  "hooks": {
    "SessionStart": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "\"$CLAUDE_PROJECT_DIR/.claude/hooks/ponytail-mode.sh\"",
            "statusMessage": "Activando modo ponytail..."
          }
        ]
      }
    ],
    "UserPromptSubmit": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "\"$CLAUDE_PROJECT_DIR/.claude/hooks/ponytail-mode.sh\""
          }
        ]
      }
    ],
    "SubagentStart": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "\"$CLAUDE_PROJECT_DIR/.claude/hooks/ponytail-mode.sh\""
          }
        ]
      }
    ]
  }
}
```

> Si ya tienes bloques `SessionStart` (p. ej. `sync-skills.sh`), añade el de
> ponytail como **otro objeto** del array, no lo reemplaces.

**3. Ignora el flag de estado** en `.gitignore` (lo escribe el hook para recordar
el nivel activo dentro de la sesión):

```
.claude/.ponytail-mode
```

**4. (Recomendado) Sincroniza también la skill `ponytail`** vía el sync de skills
upstream. Si está en `.claude/skills/ponytail/SKILL.md`, el hook inyecta **ese
cuerpo verbatim** (cero drift); si no, usa un ladder embebido de fallback. Así la
skill es la única fuente de verdad y el hook solo la mantiene prendida.

### Uso

- Por defecto arranca en `full` cada sesión. Conmuta el nivel con `/ponytail lite`,
  `/ponytail full`, `/ponytail ultra`. Apaga con `/ponytail off`, `stop ponytail`
  o `normal mode` (frase exacta, para no apagarlo a media tarea por un "normal
  mode" incidental).
- El nivel persiste en `.claude/.ponytail-mode` durante la sesión; en la nube se
  re-clona limpio, así que cada sesión vuelve al default.
- **Carve-outs automáticos** (vienen en el contexto inyectado, sin togglear): el
  modo acota la escalera a **código de producción** — los **tests nunca** se
  recortan/omiten para ser mínimos, y en **fase de diseño** (brainstorm/plan) no
  poda: explora primero y aplica la escalera solo al implementar. Resuelve de raíz
  las dos fricciones de combinar ponytail con skills de proceso (Superpowers).

### Notas

- **Requiere `jq`** (igual que `pr-summary-on-merge.sh`). Si falta, el hook no
  bloquea: no emite contexto.
- **Cambia el default** con la env var `PONYTAIL_DEFAULT_MODE` (`lite|full|ultra`).
- **Límite honesto:** el hook *inyecta* el ruleset con fuerza, pero no obliga a
  nivel de token — el modelo igual debe honrarlo (misma base que ponytail nativo).
- **Local / fidelidad total:** para statusline + modos del plugin original,
  instala el **plugin nativo de ponytail** en local; este template cubre el
  always-on en la nube, donde los plugins están desactivados.

## Cableado del resumen de PR al mergear en cualquier repo

Para que, al mergear un PR —vía la tool MCP de GitHub o, en Claude Code on the web
(donde no hay MCP de GitHub), con `gh api -X PUT …/pulls/N/merge` o `gh pr merge N`
desde Bash—, Claude reescriba automáticamente el título+cuerpo de ese PR con un
formato de resumen consistente. Tres pasos:

**1. Copia el template** a `.claude/hooks/pr-summary-on-merge.sh` y dale el bit
ejecutable:

```bash
mkdir -p .claude/hooks
curl -sSL https://raw.githubusercontent.com/vicentedomus/claude-skills/main/hooks/pr-summary-on-merge.sh \
  -o .claude/hooks/pr-summary-on-merge.sh
chmod +x .claude/hooks/pr-summary-on-merge.sh
```

**2. Regístralo como PostToolUse** en `.claude/settings.json` (comiteado), con
**los dos** matchers: el de la tool MCP y `Bash`. Sin el de `Bash`, en la web el hook
**no se dispara nunca** (pasó en questkeep: ni el resumen ni la red de firma corrían).

```json
{
  "hooks": {
    "PostToolUse": [
      {
        "matcher": "mcp__github__merge_pull_request",
        "hooks": [
          {
            "type": "command",
            "command": "\"$CLAUDE_PROJECT_DIR/.claude/hooks/pr-summary-on-merge.sh\"",
            "statusMessage": "Preparando resumen del PR mergeado..."
          }
        ]
      },
      {
        "matcher": "Bash",
        "hooks": [
          {
            "type": "command",
            "command": "\"$CLAUDE_PROJECT_DIR/.claude/hooks/pr-summary-on-merge.sh\""
          }
        ]
      }
    ]
  }
}
```

> **Repos que sincronizan los hooks con `sync-hooks.sh`** (graxvida, domus-hub): el
> script nuevo les llega solo, pero el matcher `Bash` vive en SU `settings.json` y hay
> que agregarlo a mano. El script es compatible hacia atrás: con solo el matcher MCP
> se comporta como antes.

**3. Documenta la convención** en el `CLAUDE.md` del repo, bajo una sección
"Resumen de PR al mergear" (qué secciones lleva el cuerpo, en qué idioma, footer
de sesión, cualquier regla propia del repo). El hook solo **recuerda**; el formato
concreto lo define el `CLAUDE.md` y lo redacta Claude, que tiene el contexto.

El hook inyecta la instrucción vía `additionalContext` (no bloquea el merge).
Necesita `jq` en el entorno.

- **Vía MCP** lee el `pullNumber` del payload.
- **Vía Bash** corre en *cada* comando (~15 ms cuando no hay merge) y solo cuenta un
  merge si se cumplen las dos condiciones: un segmento del comando (línea, o trozo entre `&&`, `||`, `;`, `|`)
  **empieza** por `gh api … -X PUT …/pulls/N/merge` o `gh pr merge N`, **y** la salida
  trae la prueba (`"merged":true` o `Merged pull request`). Lo segundo no es redundante:
  el corte por segmentos no entiende comillas, y un falso positivo manda reescribir el
  cuerpo de un PR que nadie mergeó. Límite conocido: un `gh api -X PUT … --jq .sha`
  no imprime la prueba y no dispara el recordatorio.
- **Red de firma opcional:** define `PR_SUMMARY_OWNER_EMAIL` en el bloque `"env"` del
  `settings.json` y, tras cada merge, el hook compara el autor del HEAD de
  `origin/main` con ese correo. Es para repos en **Vercel Hobby**, que autoriza el build
  por el autor del commit: un squash-merge de un PR ajeno deja producción en *Blocked*.
- Tras tocarlo: `bash hooks/pr-summary-on-merge.check.sh` (repos temporales, sin red).

## Cableado de spec-kit (combo vendorizado) en cualquier repo

Para dar a un repo el flujo **Spec-Driven Development** de spec-kit **ya tejido** con la
disciplina de superpowers (TDD, verificación, code review), sin correr `specify init` ni
tejer nada a mano. El combo vive vendorizado en [`speckit-combo/`](speckit-combo/) (ver su
README) y se materializa por hook cada sesión de la nube. Cuatro pasos:

**1. Copia el template del hook** a `.claude/hooks/sync-speckit.sh` y dale el bit
ejecutable:

```bash
mkdir -p .claude/hooks
curl -sSL https://raw.githubusercontent.com/vicentedomus/claude-skills/main/hooks/sync-speckit.sh \
  -o .claude/hooks/sync-speckit.sh
chmod +x .claude/hooks/sync-speckit.sh
```

**2. Crea el knob** `.claude/speckit.txt` (su sola existencia activa el combo; vacío =
versión vendorizada por defecto; una línea `@<tag>` pinea otra versión del combo desde
claude-skills):

```
# .claude/speckit.txt — vacío usa el combo de main; @v0.12.8 pinea una versión
```

**3. Regístralo como SessionStart** en `.claude/settings.json` (comiteado). Si ya tienes
un bloque `SessionStart` (p. ej. `sync-skills.sh`), añade este `command` a la misma lista:

```json
{
  "hooks": {
    "SessionStart": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "\"$CLAUDE_PROJECT_DIR/.claude/hooks/sync-speckit.sh\"",
            "statusMessage": "Materializando combo spec-kit..."
          }
        ]
      }
    ]
  }
}
```

**4. Separa durable de regenerable** en `.gitignore` — el core se regenera cada sesión;
la constitución y las specs son contenido del proyecto y **se comitean**:

```
# regenerable (lo refresca el hook cada sesión)
.claude/skills/
.specify/templates/
.specify/scripts/
.specify/workflows/
.specify/integrations/
.specify/init-options.json
.specify/integration.json
# NO ignorar (contenido del proyecto, se comitea):
#   .specify/memory/constitution.md   ← sembrada con el weave la 1ª vez, luego tuya
#   specs/
```

> **Dependencia del weave (opcional pero recomendada):** los Artículos I–III de la
> constitución referencian skills de superpowers *"si están disponibles"*. Para tenerlas,
> cablea también `sync-upstream-skills.sh` con una línea en `.claude/upstream-skills.txt`:
> ```
> obra/Superpowers   test-driven-development verification-before-completion requesting-code-review
> ```
> Sin superpowers el weave sigue vigente como disciplina inline (degrada con gracia).

Tras esto, en cualquier repo nuevo basta decir *"quiero cablear spec-kit en este repo
desde claude-skills"*: Claude sigue esta receta. Uso: `/speckit-constitution` (completa la
constitución sembrada) → `/speckit-specify` → `/speckit-plan` → `/speckit-tasks` →
rondas y modo (manual o automode) → implementación ronda por ronda, conducido por la skill
[`speckit-with-superpowers`](speckit-with-superpowers/) (agrégala a `.claude/skills.txt`). Actualizar la vendorización: ver [`speckit-combo/README.md`](speckit-combo/README.md).

### Hooks retirados

- `post-plan-todos.sh` — PostToolUse (matcher `ExitPlanMode`). Retirado: era
  estructuralmente incompatible con extended thinking. El turno con
  `ExitPlanMode` viene precedido de un bloque `thinking`, y al inyectar
  `additionalContext` el harness reescribe ese mensaje; la API lo rechaza con
  `400 … thinking or redacted_thinking blocks in the latest assistant message
  cannot be modified`. La conducta (armar una lista `TodoWrite` al aprobar un
  plan) se movió a una instrucción permanente en el `CLAUDE.md` de cada repo
  consumidor.
