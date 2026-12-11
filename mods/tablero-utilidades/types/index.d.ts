export type Paso = {
  /** '1', '2' … o '2a', '2b' para un desvío del paso 2. */
  id: string
  texto: string
  hecho: boolean
  /** Solo en un desvío: el id del paso padre. */
  padre?: string
  /** Cuándo se completó (ms) y con qué evidencia. */
  hechoEn?: number
  nota?: string
}

export type Evento = { t: number; texto: string }

export type Ledger = {
  titulo: string
  pasos: Paso[]
  /** El único paso en progreso, o null. */
  activo: string | null
  cerrado: boolean
  /** Por qué se cerró con pasos pendientes. */
  motivoCierre?: string
  /** Lo último que pasó, del más viejo al más nuevo (máx. 20). Opcional: un plan de la v0.1 no la trae. */
  bitacora?: Evento[]
}

export type Issue = {
  numero: number
  titulo: string
  url: string
  tipo: string
  areas: string[]
  creado: string
}

export type Issues = {
  repo?: string
  items: Issue[]
  actualizado?: number
  error?: string
}

declare module 'claude-code' {
  interface PluginState {
    'tablero-utilidades': {
      ledger: Shaped<Ledger | null>
      issues: Shaped<Issues>
      verTodos: Shaped<boolean>
    }
  }
}
