import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

import type { Issues, Ledger } from '../types'
import { aplicar, comoTexto, dias, hace, issuesDe, repoDe, resumen, type Accion } from './ledger'

const PANE = 'tablero'
const TITULO = 'Tablero'
const TOOL = 'mcp__tablero-utilidades__ledger'
const CADA = 10 * 60 * 1000

// Cambiar la etiqueta si cambia la forma: declina lo que guardó una versión anterior.
const ledger = atom({ plugin: 'tablero-utilidades', key: 'ledger' } as const, null as Ledger | null, {
  shape: 'ledger-1',
})
const issues = atom({ plugin: 'tablero-utilidades', key: 'issues' } as const, { items: [] } as Issues, {
  shape: 'issues-1',
})
const verTodos = atom({ plugin: 'tablero-utilidades', key: 'verTodos' } as const, false, { shape: 'ver-1' })
const VISIBLES = 5
const VIEJO = 30 // días: un Issue con más de esto se marca en ámbar

const DESCRIPCION = [
  'Ledger fijo del plan en curso, visible en el panel «Tablero» al lado del chat.',
  'Úsalo en lugar de re-publicar el checklist en el chat: créalo al aprobar un plan de 2+ pasos y avanza aquí.',
  'Acciones: crear (titulo, pasos[]), activar (paso), completar (paso + texto opcional = evidencia corta, p. ej. «tsc ✓ · 4 pruebas»; pasa solo al siguiente),',
  'desvio (paso padre de primer nivel + texto: crea 2a, 2b… en progreso), cerrar (texto = motivo si quedan pendientes), ver.',
  'Responde con el checklist actualizado.',
].join(' ')

async function refrescar($: EngineInterface) {
  const { stdout: remoto } = await $.process.run(['git', 'remote', 'get-url', 'origin']).catch(() => ({ stdout: '' }))
  const repo = repoDe(remoto)
  if (!repo) {
    await update($, issues, v => ({ ...v, error: 'Esta carpeta no tiene remoto de GitHub.' }))
    return
  }
  const ruta = `repos/${repo}/issues?labels=triage&state=open&per_page=50`
  let json: string | undefined
  // gh (con su sesión) primero; si no está, la API pública (solo repos públicos).
  const gh = await $.process.run(['gh', 'api', ruta]).catch(() => undefined)
  if (gh?.exitCode === 0) json = gh.stdout
  else {
    const web = await $.http
      .fetch(`https://api.github.com/${ruta}`, { headers: { Accept: 'application/vnd.github+json' } })
      .catch(() => undefined)
    if (web?.ok) json = web.text
  }
  const ahora = await $.clock.now()
  if (json === undefined) {
    await update($, issues, v => ({ ...v, repo, error: 'Sin acceso a GitHub: inicia sesión en gh o conecta GitHub.' }))
    return
  }
  const items = issuesDe(json)
  await update($, issues, () => ({ repo, items, actualizado: ahora }))
}

// $.state vive en memoria y se pierde si Claude se reinicia; $.store tampoco sobrevivió a un
// reinicio en la nube (2026-12-11). El ledger se respalda en un archivo propio, por sesión.
async function archivo($: EngineInterface) {
  const { stdout } = await $.process.run(['printenv', 'HOME'])
  return `${stdout.trim()}/.claude/tablero-utilidades/${await $.session.id()}.json`
}

async function guardar($: EngineInterface, l: Ledger | null) {
  await update($, ledger, () => l)
  await $.fs.write(await archivo($), JSON.stringify(l))
}

async function restaurar($: EngineInterface) {
  if (await read($, ledger)) return
  const texto = await $.fs.read(await archivo($)).catch(() => 'null') // sin archivo: sesión sin plan
  const guardado = JSON.parse(texto) as Ledger | null
  if (guardado) await update($, ledger, () => guardado)
}

// En el teléfono el panel no se dibuja (probado 2026-12-11): ahí el checklist va en el chat.
async function soloTelefono($: EngineInterface) {
  const s = await $.session.surfaces()
  return s.length > 0 && s.every(x => x === 'mobile')
}

const EN_CHAT = ' Vicente está solo en el teléfono y no ve el panel: muestra el checklist en tu respuesta.'

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    const started = await next(e)
    await restaurar($).catch(error => $.ui.log(`tablero: no se restauró el plan: ${String(error)}`, { to: 'debug' }))
    await $.tool.register({
      name: 'ledger',
      title: 'Ledger del plan',
      description: DESCRIPCION,
      isDeferred: false,
      inputSchema: {
        type: 'object',
        properties: {
          accion: { type: 'string', enum: ['crear', 'activar', 'completar', 'desvio', 'cerrar', 'ver'] },
          titulo: { type: 'string' },
          pasos: { type: 'array', items: { type: 'string' } },
          paso: { type: 'string', description: 'id del paso: "2" o "2a"' },
          texto: { type: 'string' },
        },
        required: ['accion'],
      },
    })
    await $.command.register({ name: 'tablero', description: 'Abre el panel Tablero (plan e Issues con triage)' })
    void $.ui.open({ id: PANE, title: TITULO })
    void refrescar($).catch(error => $.ui.log(`tablero: ${String(error)}`, { to: 'debug' }))
    $.clock.every(CADA, () => void refrescar($).catch(() => undefined))

    return started
  })

  // Al arrancar la sesión aún no hay app conectada (no-surface): se abre cuando una se conecta.
  on('session.attach', async ($, e, next) => {
    const r = await next(e)
    if (e.surface !== 'mobile') void $.ui.open({ id: PANE, title: TITULO }).catch(() => undefined)
    return r
  })

  on('command.run', { command: 'tablero' }, async $ => {
    await $.ui.open({ id: PANE, title: TITULO })
    return { text: 'Tablero abierto.' }
  })

  on('tool.run', { tool: TOOL }, async ($, e) => {
    const a = e as unknown as Accion
    await restaurar($)
    const antes = await read($, ledger)
    const { ledger: despues, error } = aplicar(antes, a, await $.clock.now())
    if (error) return { deny: error }
    await guardar($, despues)
    // Cada movimiento del plan trae el panel a la vista (en el teléfono no se dibuja).
    if (!(await soloTelefono($))) void $.ui.open({ id: PANE, title: TITULO }).catch(() => undefined)
    // el resultado de una herramienta del mod va como texto
    return { result: comoTexto(despues) + ((await soloTelefono($)) ? `\n\n${EN_CHAT.trim()}` : '') }
  })

  // Una línea por mensaje del usuario mientras haya plan abierto: me orienta tras un resumen
  // del contexto sin tocar el system prompt (que rompería la caché).
  on('prompt.submit', async ($, e, next) => {
    const l = await read($, ledger)
    if (!l || l.cerrado) return next(e)
    const linea = (await soloTelefono($))
      ? `${resumen(l)} Avanza con la herramienta ledger.${EN_CHAT}`
      : `${resumen(l)} Avanza con la herramienta ledger; no re-publiques el checklist en el chat.`
    return next({ ...e, context: [...(e.context ?? []), linea] })
  }).catch(($, e, next) => next(e)) // si falla, el mensaje entra igual, sin la línea

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text, Link, Button, Progress } = $.ui.resolve(e)
    const l = await read($, ledger)
    const v = await read($, issues)
    const todos = await read($, verTodos)
    const ahora = await $.clock.now()

    const cap = (texto: string) => (
      <Text size="caption" weight="semibold" color="subtle">
        {texto.toUpperCase()}
      </Text>
    )
    const hechos = l ? l.pasos.filter(p => p.hecho).length : 0
    const total = l?.pasos.length ?? 0
    const pct = total ? Math.round((hechos / total) * 100) : 0
    const bitacora = (l?.bitacora ?? []).slice(-3).reverse()
    const lista = todos ? v.items : v.items.slice(0, VISIBLES)
    const resto = v.items.length - lista.length
    const viejos = v.items.filter(i => dias(i.creado, ahora) > VIEJO).length

    return (
      <Box flexDirection="column" gap="md">
        {/* ── Plan · línea de tiempo (variante C) ── */}
        {!l && (
          <Box flexDirection="column" gap="xs">
            {cap('Plan')}
            <Text color="subtle">Sin plan en curso.</Text>
          </Box>
        )}
        {l && (
          <Box flexDirection="column" gap="sm">
            <Box flexDirection="row" justifyContent="space-between" gap="sm">
              <Text size="heading" weight="semibold" wrap="truncate-end">
                {l.titulo}
              </Text>
              <Text size="footnote" color="subtle" tabular>
                {`${hechos}/${total} · ${pct} %`}
              </Text>
            </Box>
            <Progress label="Avance del plan" value={hechos} max={total} valueText={`${hechos} de ${total}`} color="claude" />
          </Box>
        )}
        {l && (
          <Box flexDirection="column" gap="sm">
            {l.pasos.map(p => {
              const activo = p.id === l.activo
              const marca = p.hecho ? '●' : activo ? '◉' : '○'
              const color = p.hecho ? 'success' : activo ? 'claude' : 'inactive'
              return (
                <Box key={`paso-${p.id}`} flexDirection="row" gap="sm" marginLeft={p.padre ? 'lg' : 0}>
                  <Text color={color}>{marca}</Text>
                  <Box flexDirection="column" flexShrink={1}>
                    <Text weight={activo ? 'semibold' : 'regular'} color={p.hecho || activo ? 'text' : 'inactive'}>
                      {`${p.id} · ${p.texto}`}
                      {activo ? <Text color="claude"> · ahora</Text> : ''}
                    </Text>
                    {p.hecho && (p.hechoEn || p.nota) && (
                      <Text size="footnote" color="subtle">
                        {[p.hechoEn ? `hace ${hace(p.hechoEn, ahora)}` : '', p.nota ?? ''].filter(Boolean).join(' · ')}
                      </Text>
                    )}
                  </Box>
                </Box>
              )
            })}
            {l.cerrado && (
              <Text size="footnote" color="subtle">
                {`Cerrado${l.motivoCierre ? `: ${l.motivoCierre}` : ''}`}
              </Text>
            )}
          </Box>
        )}

        {/* ── Bitácora (de la variante A) ── */}
        {bitacora.length > 0 && (
          <Box flexDirection="column" gap="xs">
            {cap('Bitácora')}
            {bitacora.map(ev => (
              <Text size="footnote" color="subtle" maxLines={2}>
                <Text tabular>{`hace ${hace(ev.t, ahora)}`}</Text>
                {` · ${ev.texto}`}
              </Text>
            ))}
          </Box>
        )}

        {/* ── Issues sin revisar ── */}
        <Box flexDirection="column" gap="sm" marginTop="sm">
          <Box flexDirection="row" justifyContent="space-between" gap="sm">
            {cap(`Issues sin revisar${v.actualizado === undefined ? '' : ` · ${v.items.length}`}`)}
            {v.repo && (
              <Text size="footnote" color="subtle" mono>
                {v.repo.split('/')[1] ?? v.repo}
              </Text>
            )}
          </Box>
          {v.error && <Text color="warning">{v.error}</Text>}
          {!v.error && v.actualizado !== undefined && v.items.length === 0 && <Text color="subtle">Nada con triage.</Text>}
          {lista.map(i => (
            <Box key={`issue-${i.numero}`} flexDirection="row" justifyContent="space-between" gap="sm">
              <Box flexShrink={1}>
                <Link href={i.url} label={`#${i.numero} ${i.titulo}`} />
              </Box>
              <Text size="footnote" tabular color={dias(i.creado, ahora) > VIEJO ? 'warning' : 'subtle'}>
                {hace(i.creado, ahora)}
              </Text>
            </Box>
          ))}
          {(resto > 0 || todos) && v.items.length > VISIBLES && (
            <Box flexDirection="row" gap="sm" alignItems="center">
              <Button key="ver-todos" variant="secondary" onPress={() => void update($, verTodos, t => !t)}>
                {todos ? 'Ver menos' : `Ver ${resto} más`}
              </Button>
              {viejos > 0 && <Text size="footnote" color="warning">{`${viejos} llevan más de ${VIEJO} d`}</Text>}
            </Box>
          )}
          <Box flexDirection="row" justifyContent="space-between" alignItems="center" gap="sm">
            <Button key="actualizar" variant="secondary" onPress={() => void refrescar($)}>
              Actualizar
            </Button>
            {v.actualizado !== undefined && (
              <Text size="footnote" color="subtle">{`hace ${hace(v.actualizado, ahora)}`}</Text>
            )}
          </Box>
        </Box>
      </Box>
    )
  })
}
