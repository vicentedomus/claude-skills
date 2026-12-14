---
name: supabase-health
description: >-
  Revisa la salud del proyecto Supabase de Domus (BD ifqwrtheakkvgezewxqx) leyendo métricas de
  infraestructura en vivo (CPU, disk IO + saldo de ráfagas inferido, espacio, RAM, egress, conexiones) vía
  Metrics API e introspección de Postgres (pg_stat_statements, advisors, logs), las evalúa
  contra umbrales y manda un resumen accionable a WhatsApp vía webhook de n8n. Dispara con
  "revisa la BD", "cómo está Supabase", "estado de la base", "por qué está lenta la página",
  "diagnostica el CPU/IO/egress", o como monitoreo matutino programado.
---

# Salud de Supabase (monitoreo matutino proactivo)

Esta skill detecta de forma **proactiva** los problemas que tiraron o ralentizaron
la página (disk IO, egress, CPU, RAM, conexiones) **antes** de que se vuelvan una
caída. Lee el estado real de la infraestructura + la causa raíz en Postgres, lo
evalúa contra umbrales fijos, y manda un resumen a WhatsApp por n8n.

**Proyecto Supabase:** `BD Domus` = `ifqwrtheakkvgezewxqx` (Postgres 17, us-east-1).

**Filosofía:** dos capas que se complementan.
1. **Infra real** (Metrics API): los números exactos de CPU/IO/disco/RAM/egress.
2. **Causa raíz** (Postgres): *por qué* — queries lentas, seq scans, índices
   faltantes, conexiones colgadas. Aquí está casi siempre el arreglo accionable.

## Recursos incluidos

- `references/metrics.md` — cómo leer la Metrics API (endpoint, auth) y el catálogo
  de series Prometheus relevantes. **La primera vez, captura los nombres reales** de
  las series (la API está en beta) y fíjalos aquí.
- `references/queries.md` — **todas las consultas SQL canónicas** de diagnóstico
  (ejecutar con la tool MCP `execute_sql`, proyecto `ifqwrtheakkvgezewxqx`). Léelo
  siempre antes de consultar.
- `references/thresholds.md` — los umbrales OK / WARN / CRIT (ajustables).
- `scripts/fetch_metrics.sh` — hace el `curl` al endpoint de métricas con el
  `service_role` key del entorno y extrae las series clave a un resumen compacto.
  Toma **dos muestras** separadas ~90s (`METRICS_INTERVAL`) para poder publicar
  **tasas** de swap-out y egress, que es lo que decide el status.
- `PROMPT.md` — el prompt exacto para la sesión programada de las 8 am.

## Proceso (sigue estos pasos en orden)

Crea una lista de tareas con estos pasos para no saltarte ninguno.

### 1. Métricas de infraestructura (Metrics API)

Corre `bash scripts/fetch_metrics.sh`. Lee el `service_role` key de la variable de
entorno `SUPABASE_SERVICE_ROLE_KEY`.

- **Córrelo tal cual, sin nada antes en el mismo comando.** NO compruebes el key
  con `echo`/`printenv`/`env`: el script ya avisa si falta, y algo como
  `${SUPABASE_SERVICE_ROLE_KEY:-NO}` **imprime el key** cuando sí está. El filtro del
  modo automático bloquea el comando entero (`[Credential Materialization]`) y el
  script no llega a correr (pasó el 2026-11-10: la corrida salió sin infra y culpó al
  entorno, pero el key estaba y era válido).
- **Si un comando se bloquea**, reintenta `bash scripts/fetch_metrics.sh` solo antes
  de omitir la sección. Repórtalo como "bloqueado" solo si ese reintento limpio
  también se bloquea; no digas que faltó el key si no lo comprobaste.
- **Si el key NO está definido**: NO te detengas. Omite esta sección, sigue con la
  introspección de BD (que ya cubre la causa raíz) y **anótalo en el resumen**
  ("⚠️ faltó SUPABASE_SERVICE_ROLE_KEY: sin métricas de infra").
- Si está: revisa CPU busy %, el **saldo de ráfagas** (CPU steal e IO contra la base
  sostenida, del bloque `# Tasas`; Supabase no expone el saldo real, ver
  `thresholds.md`), espacio de disco usado
  (**el % de `/data`**; el de `/` (OS+WAL) es informativo, alto por diseño — ver
  `thresholds.md`), RAM, conexiones. Compáralo con `references/thresholds.md`.
- **Swap y egress se evalúan con el bloque `# Tasas`, no con los absolutos.** El
  script toma dos muestras (~90s) y calcula swap-out MB/min y egress GB/día; los MB
  de swap residentes y los GB de egress acumulados son contexto, no señal. Si el
  bloque dice **"las dos muestras son idénticas"**, el endpoint no refrescó: repite
  con `METRICS_INTERVAL=120` y **no** reportes esa corrida como tasas en cero.
- La **primera ejecución**: confirma los nombres reales de las series contra
  `references/metrics.md` y corrígelos si Supabase los cambió.

### 2. Introspección de Postgres (causa raíz)

Lee `references/queries.md` y ejecuta con `execute_sql` (en este orden):
1. **Cache hit ratio** — bajo ⇒ disk IO.
2. **Top queries** por tiempo total, por bloques leídos (IO) y por filas devueltas
   (egress) desde `pg_stat_statements`. Encabeza la tabla con la **ventana**
   (`stats_reset`), y **antes de recomendar "hidratar en cliente" corre la #2b**:
   una query sin `row_to_json` ya está hidratada y su costo está en otro lado
   (RLS/índices). El 2026-08-05 se recomendó hidratar la query más cara de la BD
   cuando llevaba semanas hidratada.
3. **Seq scans** sobre tablas grandes.
4. **Conexiones**: activas / idle-in-transaction / long-running.
5. **Tamaños y bloat** de tablas/índices; índices sin uso.

### 3. Advisors y logs

- `get_advisors(project_id, type="performance")` → índices faltantes, FKs sin índice,
  políticas RLS costosas. Incluye el link de remediación.
- `get_logs(project_id, service="postgres")` y `service="api"` → errores, OOM,
  "disk full", límite de conexiones, 5xx en las últimas 24h.
- **Filtra por `error_severity` y reporta TODA línea `ERROR`/`FATAL`/`PANIC`, con su
  texto literal y su hora.** Los logs de Postgres son ~90% `checkpoint complete` /
  `logical decoding` rutinarios y un error real se ahoga entre ellos si solo los
  hojeas. Un `ERROR` es un hallazgo aunque las métricas estén perfectas: el
  2026-08-03 se pasó por alto un `column "dias_sin_reporte" does not exist` (una
  query rota de la skill `resumen-ejecutivo`) que llevaba horas fallando.
- **Clasifica cada `ERROR` por su origen ANTES de contarlo.** El log trae
  `application_name` y `user_name`, y no todo `ERROR` es de la app:
  - `postgrest` / `authenticator` → **error de aplicación**: lo sufrió un usuario
    real en la web app. Es lo único que sube el semáforo a WARN.
  - `mgmt-api` / `postgres` → SQL **ad-hoc por MCP** (la consola, una skill, o una
    sesión de Claude). El texto de la query lo confirma: lleva pegado
    `-- source: POST /mcp` y `-- user: oauth:…`.

  **No los escondas — sepáralos.** Una query rota de una skill cae justo en este
  cubo (2026-08-03, el `dias_sin_reporte` de arriba) y sí hay que arreglarla. Lo que
  distingue una cosa de la otra es la **repetición**: una skill rota falla cada vez
  que corre y su SQL se parece al de la skill; un typo de sesión exploratoria aparece
  una vez y nunca más. Van como nota aparte, fuera del conteo de errores de app: el
  2026-09-15 el WARN lo dispararon 3 × `42703` (`v.fecha_limite_prorroga`,
  `ev.fecha_entrega_real`, `t.fecha_inicio_programada`) que eran typos del MCP de la
  propia sesión de monitoreo — cero errores reales de la app esa ventana.
- **Si un `service` falla, prueba los otros antes de concluir "endpoint caído".**
  `postgres`, `api`, `auth`, `storage` y `realtime` son fuentes independientes: que
  una dé `FetchException` no implica que el logging esté caído. Reporta *cuál*
  falló y cuáles sí respondieron — el 2026-08-03 se reportó "endpoint caído" cuando
  solo `api` fallaba (4/4 intentos) y `postgres`/`auth` respondían normal.
- **Egress** (ver `queries.md` #9): en los api logs busca un mismo endpoint repetido
  muchas veces en segundos (re-fetch en loop), `select=*` sobre vistas grandes, y
  clientes `HeadlessChrome` o WebSockets de Realtime. Es la causa típica de un salto
  súbito de egress.

- **Avisos del checklist** (`queries.md` #10): `checklist_avisos_fallidos(now() - interval '24 hours')`. Cada fila es
  un aviso de WhatsApp que nadie recibió (se reintentó 3 veces): repórtala con su lote y su error. El workflow
  `Checklist - Mantenimiento` de n8n también los avisa a diario; si n8n está caído, este chequeo es el único que los ve.

- **Fechas en hora de Mérida** (`queries.md` #11): debe regresar cero filas. Cada fila es una columna con valor por
  omisión, una función, una vista o un cron que saca «hoy» del día UTC (de las 18:00 a la medianoche ya es mañana en
  Mérida). Repórtala con su tipo y nombre, y que se corrija con `(now() at time zone 'America/Merida')::date`.

### 4. Evaluar estado global

Combina todo y asigna `status` global = el peor de los hallazgos:
- **CRIT** si hay error grave en logs (disco lleno, OOM, límite de conexiones), o
  alguna métrica cruzó umbral CRIT.
- **WARN** si hay métricas en zona WARN, advisors de performance importantes, o
  queries claramente problemáticas.
- **OK** si todo está dentro de rango.

Prioriza los **hallazgos accionables** (máx ~5): qué medir → qué hacer (ej. "falta
índice en `reportes_avance.tarea_id` → seq scan de 1.2M filas → crear índice").

### 5. Notificar por WhatsApp (n8n)

Haz `POST` del payload JSON (ver abajo) al webhook de n8n
`https://n8n.vichon8n.tech/webhook/supabase-health`. El workflow
`DomusBot - Alerta Salud Supabase` formatea el resumen como **texto libre** y lo
manda por WhatsApp a través del sub-workflow **Guard CSW** (que respeta la ventana
de 24 h: si está cerrada, encola el mensaje y manda el template de pendientes). No
hay plantilla que aprobar ni credencial que configurar en este flujo.

```bash
curl -sS -X POST https://n8n.vichon8n.tech/webhook/supabase-health \
  -H 'Content-Type: application/json' \
  -d @payload.json
```

**Payload:**
```json
{
  "project": "BD Domus",
  "date": "YYYY-MM-DD",
  "status": "OK|WARN|CRIT",
  "summary": "1-2 frases en español, claras y accionables",
  "metrics": {
    "cpu_pct": 0,
    "disk_io_burst_pct": 0,
    "disk_used_pct": 0,
    "disk_os_pct": 0,
    "ram_pct": 0,
    "egress_note": "",
    "connections": ""
  },
  "findings": ["hallazgo accionable 1", "hallazgo accionable 2"]
}
```

Si una métrica no se pudo leer (p. ej. faltó el key), pon `null` y dilo en `summary`.
`disk_used_pct` = mount **`/data`** (datos Postgres, el accionable); `disk_os_pct` =
mount **`/`** (OS+WAL, informativo). El `status` de disco se decide con `/data`.
`disk_io_burst_pct` = la línea `disco vs base` del bloque `# Tasas` (% de la base
sostenida del disco en la muestra; > 100 = gastando saldo), **no** el saldo restante: n8n
lo pinta como "IO burst". `cpu_pct` = `CPU busy`; un steal en WARN/CRIT va en `findings`.
`egress_note` lleva la **tasa** del bloque `# Tasas` (p. ej. "~0.2 GB/día, sin salto"),
no el contador acumulado — 61 GB desde el arranque no le dice nada a nadie.
(ponytail: el payload no cambia de forma; el workflow de n8n que lo renderiza sigue igual.)

> ⚠️ **El `date` define el nombre del archivo del reporte.** El workflow guarda el
> HTML en Supabase Storage como `salud-<date>.html` (con `x-upsert`, sobreescribe) y
> el WhatsApp enlaza a ese archivo vía el `reporte-viewer`. En una corrida **real**
> usa SIEMPRE la fecha de hoy (`YYYY-MM-DD`).
>
> **Para validar/probar el webhook (no es una corrida real), NUNCA uses la fecha de
> hoy:** pon `"date": "TEST"` para que escriba `salud-TEST.html` y **no pise el
> reporte del día**. Un disparo de prueba con la fecha real contamina el reporte de
> producción y, por caché del viewer, puede quedar visible un buen rato. El payload
> de prueba debe ser claramente sintético (p. ej. `summary` que diga "prueba de
> webhook").

### 6. Cerrar

Deja en el chat de la sesión el análisis completo (tablas de queries, números). El
resumen a WhatsApp es el digest; el detalle queda en el historial de la sesión.
