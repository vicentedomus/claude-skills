import type { Issue, Ledger, Paso } from '../types'

export type Accion = {
  accion: 'crear' | 'activar' | 'completar' | 'desvio' | 'cerrar' | 'ver'
  titulo?: string
  pasos?: string[]
  paso?: string
  texto?: string
}

type Salida = { ledger: Ledger | null; error?: string }

const pendientesDe = (l: Ledger, id: string) =>
  l.pasos.filter(p => p.padre === id && !p.hecho)

// El siguiente en progreso: el primer paso sin hacer que no espera a sus desvíos.
const siguiente = (l: Ledger): string | null =>
  l.pasos.find(p => !p.hecho && pendientesDe(l, p.id).length === 0)?.id ?? null

const con = (l: Ledger, t: number, texto: string): Ledger => ({
  ...l,
  bitacora: [...(l.bitacora ?? []), { t, texto }].slice(-20),
})

export function aplicar(l: Ledger | null, a: Accion, ahora = 0): Salida {
  if (a.accion === 'crear') {
    const pasos = (a.pasos ?? []).map(t => t.trim()).filter(Boolean)
    if (!a.titulo?.trim() || pasos.length === 0) {
      return { ledger: l, error: 'crear necesita titulo y al menos un paso.' }
    }
    const nuevo: Ledger = {
      titulo: a.titulo.trim(),
      pasos: pasos.map((texto, i) => ({ id: String(i + 1), texto, hecho: false })),
      activo: '1',
      cerrado: false,
    }
    return { ledger: con(nuevo, ahora, `Plan creado: ${pasos.length} pasos`) }
  }
  if (a.accion === 'ver') return { ledger: l }
  if (!l || l.cerrado) return { ledger: l, error: 'No hay un plan abierto: usa crear.' }

  if (a.accion === 'cerrar') {
    const faltan = l.pasos.filter(p => !p.hecho).map(p => p.id)
    if (faltan.length > 0 && !a.texto?.trim()) {
      return {
        ledger: l,
        error: `Quedan pendientes ${faltan.join(', ')}: para cerrar así, manda texto con el motivo y avísale al usuario.`,
      }
    }
    const motivo = a.texto?.trim() || undefined
    const cerrado = { ...l, activo: null, cerrado: true, motivoCierre: motivo }
    return { ledger: con(cerrado, ahora, `Plan cerrado${motivo ? `: ${motivo}` : ''}`) }
  }

  const paso = l.pasos.find(p => p.id === a.paso)
  if (!paso) return { ledger: l, error: `No existe el paso "${a.paso ?? ''}".` }

  if (a.accion === 'activar') return { ledger: con({ ...l, activo: paso.id }, ahora, `${paso.id} en progreso`) }

  if (a.accion === 'completar') {
    const faltan = pendientesDe(l, paso.id)
    if (faltan.length > 0) {
      return {
        ledger: l,
        error: `Completa primero sus desvíos: ${faltan.map(p => p.id).join(', ')}.`,
      }
    }
    const nota = a.texto?.trim() || undefined
    const hechos = {
      ...l,
      pasos: l.pasos.map(p => (p.id === paso.id ? { ...p, hecho: true, hechoEn: ahora, nota } : p)),
    }
    return { ledger: con({ ...hechos, activo: siguiente(hechos) }, ahora, `${paso.id} hecho${nota ? `: ${nota}` : ''}`) }
  }

  // desvio: sub-paso del paso dado (solo de un paso de primer nivel), queda en progreso.
  if (paso.padre) return { ledger: l, error: 'Un desvío cuelga de un paso de primer nivel.' }
  if (!a.texto?.trim()) return { ledger: l, error: 'desvio necesita texto.' }
  const hijos = l.pasos.filter(p => p.padre === paso.id)
  const nuevo: Paso = {
    id: paso.id + String.fromCharCode(97 + hijos.length),
    texto: a.texto.trim(),
    hecho: false,
    padre: paso.id,
  }
  const ultimo = hijos.at(-1)?.id ?? paso.id
  const i = l.pasos.findIndex(p => p.id === ultimo) + 1
  const conDesvio = { ...l, pasos: [...l.pasos.slice(0, i), nuevo, ...l.pasos.slice(i)], activo: nuevo.id }
  return { ledger: con(conDesvio, ahora, `${nuevo.id} abierto (desvío): ${nuevo.texto}`) }
}

export function comoTexto(l: Ledger | null): string {
  if (!l) return 'Sin plan.'
  const filas = l.pasos.map(p => {
    const sangria = p.padre ? '    ' : ''
    const desvio = p.padre ? '(desvío) ' : ''
    const marca = p.id === l.activo ? ' → (en progreso)' : ''
    const nota = p.nota ? ` — ${p.nota}` : ''
    return `${sangria}- [${p.hecho ? 'x' : ' '}] ${p.id}. ${desvio}${p.texto}${nota}${marca}`
  })
  const cierre = l.cerrado ? `\n_Cerrado${l.motivoCierre ? `: ${l.motivoCierre}` : ''}_` : ''
  return `**${l.titulo}**\n${filas.join('\n')}${cierre}`
}

export function resumen(l: Ledger): string {
  const hechos = l.pasos.filter(p => p.hecho).length
  const activo = l.pasos.find(p => p.id === l.activo)
  return `Plan «${l.titulo}»: ${hechos}/${l.pasos.length} hechos${activo ? `, en progreso ${activo.id}. ${activo.texto}` : ''}.`
}

/** owner/repo desde la URL del remoto (https, ssh o el proxy local de la nube). */
export function repoDe(remoto: string): string | undefined {
  const m = remoto.trim().match(/[:/]([^/:]+)\/([^/]+?)(?:\.git)?\/?$/)
  return m ? `${m[1]}/${m[2]}` : undefined
}

const SIN_AREA = new Set(['bug', 'enhancement', 'triage'])

export function issuesDe(json: string): Issue[] {
  const lista = JSON.parse(json) as Array<{
    number: number
    title: string
    html_url: string
    created_at: string
    pull_request?: unknown
    labels: Array<{ name: string }>
  }>
  return lista
    .filter(i => !i.pull_request)
    .map(i => {
      const labels = i.labels.map(x => x.name)
      return {
        numero: i.number,
        titulo: i.title,
        url: i.html_url,
        tipo: labels.includes('bug') ? 'bug' : labels.includes('enhancement') ? 'mejora' : '',
        areas: labels.filter(x => !SIN_AREA.has(x)),
        creado: i.created_at,
      }
    })
}

export const dias = (desde: string, ahora: number) => Math.floor((ahora - Date.parse(desde)) / 86400000)

export function hace(desde: string | number, ahora: number): string {
  const t = typeof desde === 'number' ? desde : Date.parse(desde)
  const min = Math.max(0, Math.round((ahora - t) / 60000))
  if (min < 60) return `${min} min`
  if (min < 60 * 24) return `${Math.round(min / 60)} h`
  return `${Math.round(min / 1440)} d`
}
