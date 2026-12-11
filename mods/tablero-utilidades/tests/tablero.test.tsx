import { expect, test } from 'claude-code/testing'

import { aplicar, comoTexto, issuesDe, repoDe } from '../hooks/ledger'

const PANE = {
  plugin: 'tablero-utilidades',
  component: 'Pane',
  requestId: 'tablero',
  props: {
    title: 'Tablero',
    isFocused: false,
    bodyColumns: 60,
    placement: 'dock',
    scroll: { offset: 0, bodyRows: 30 },
    view: {},
  },
} as const

test('ledger: completar pasa solo al siguiente y un desvío se cierra antes que su padre', async () => {
  let { ledger } = aplicar(null, { accion: 'crear', titulo: 'Plan', pasos: ['Uno', 'Dos', 'Tres'] })
  expect(ledger?.activo).toBe('1')

  ledger = aplicar(ledger, { accion: 'completar', paso: '1', texto: 'tsc ✓' }, 1000).ledger
  expect(ledger?.activo).toBe('2')
  expect(ledger?.pasos[0]).toEqual({ id: '1', texto: 'Uno', hecho: true, hechoEn: 1000, nota: 'tsc ✓' })
  expect(ledger?.bitacora?.at(-1)).toEqual({ t: 1000, texto: '1 hecho: tsc ✓' })

  ledger = aplicar(ledger, { accion: 'desvio', paso: '2', texto: 'Arreglar algo' }).ledger
  ledger = aplicar(ledger, { accion: 'desvio', paso: '2', texto: 'Otra cosa' }).ledger
  expect(ledger?.pasos.map(p => p.id)).toEqual(['1', '2', '2a', '2b', '3'])
  expect(ledger?.activo).toBe('2b')

  const bloqueado = aplicar(ledger, { accion: 'completar', paso: '2' })
  expect(bloqueado.error).toBe('Completa primero sus desvíos: 2a, 2b.')

  ledger = aplicar(ledger, { accion: 'completar', paso: '2b' }).ledger
  expect(ledger?.activo).toBe('2a')
  ledger = aplicar(ledger, { accion: 'completar', paso: '2a' }).ledger
  expect(ledger?.activo).toBe('2')
  ledger = aplicar(ledger, { accion: 'completar', paso: '2' }).ledger
  expect(ledger?.activo).toBe('3')

  expect(comoTexto(ledger)).toBe(
    [
      '**Plan**',
      '- [x] 1. Uno — tsc ✓',
      '- [x] 2. Dos',
      '    - [x] 2a. (desvío) Arreglar algo',
      '    - [x] 2b. (desvío) Otra cosa',
      '- [ ] 3. Tres → (en progreso)',
    ].join('\n'),
  )
})

test('ledger: no cierra con pendientes sin motivo', async () => {
  const { ledger } = aplicar(null, { accion: 'crear', titulo: 'P', pasos: ['a', 'b'] })
  expect(aplicar(ledger, { accion: 'cerrar' }).error).toBe(
    'Quedan pendientes 1, 2: para cerrar así, manda texto con el motivo y avísale al usuario.',
  )
  const cerrado = aplicar(ledger, { accion: 'cerrar', texto: 'Vicente lo pausó' }).ledger
  expect(cerrado?.cerrado).toBe(true)
  expect(aplicar(cerrado, { accion: 'completar', paso: '1' }).error).toBe('No hay un plan abierto: usa crear.')
  expect(aplicar(ledger, { accion: 'desvio', paso: '9', texto: 'x' }).error).toBe('No existe el paso "9".')
})

test('repo e issues: remoto del proxy de la nube, ssh y https; sin PRs', async () => {
  expect(repoDe('http://local_proxy@127.0.0.1:41234/git/vicentedomus/domus-hub\n')).toBe('vicentedomus/domus-hub')
  expect(repoDe('git@github.com:vicentedomus/questkeep.git')).toBe('vicentedomus/questkeep')
  expect(repoDe('https://github.com/vicentedomus/sistema-sokal.git')).toBe('vicentedomus/sistema-sokal')
  expect(repoDe('')).toBe(undefined)

  const items = issuesDe(
    JSON.stringify([
      {
        number: 7,
        title: '[bug] Algo',
        html_url: 'https://github.com/o/r/issues/7',
        created_at: '2026-12-10T00:00:00Z',
        labels: [{ name: 'bug' }, { name: 'triage' }, { name: 'obra' }],
      },
      { number: 8, title: 'PR', html_url: 'x', created_at: 'x', labels: [], pull_request: {} },
    ]),
  )
  expect(items).toEqual([
    {
      numero: 7,
      titulo: '[bug] Algo',
      url: 'https://github.com/o/r/issues/7',
      tipo: 'bug',
      areas: ['obra'],
      creado: '2026-12-10T00:00:00Z',
    },
  ])
})

test('el panel pinta el plan y los issues, en cada superficie', async ($, on) => {
  on('clock.now', () => ({ value: Date.parse('2026-12-11T12:00:00Z') }))
  on('state.get', (_, e) =>
    e.key === 'ledger'
      ? {
          value: {
            value: { shape: 'ledger-1', value: {
              titulo: 'Mi plan',
              pasos: [
                { id: '1', texto: 'Hecho', hecho: true, hechoEn: Date.parse('2026-12-11T11:55:00Z'), nota: 'tsc ✓' },
                { id: '2', texto: 'Ahora', hecho: false },
              ],
              activo: '2',
              cerrado: false,
              bitacora: [{ t: Date.parse('2026-12-11T11:55:00Z'), texto: '1 hecho: tsc ✓' }],
            } },
            version: 1,
          },
        }
      : {
          value: {
            value: { shape: 'issues-1', value: {
              repo: 'o/r',
              items: [
                {
                  numero: 7,
                  titulo: '[bug] Algo',
                  url: 'https://github.com/o/r/issues/7',
                  tipo: 'bug',
                  areas: ['obra'],
                  creado: '2026-12-10T00:00:00Z',
                },
              ],
              actualizado: Date.parse('2026-12-11T00:00:00Z'),
            } },
            version: 1,
          },
        },
  )

  for (const surface of ['desktop', 'mobile'] as const) {
    const ui = await $.ui.mount({ ...PANE, surface })
    expect((await ui.find({ type: 'Text', text: /2 · Ahora/ }))?.text).toContain('· ahora')
    expect((await ui.find({ type: 'Text', text: /^hace 5 min · tsc/ }))?.text).toBe('hace 5 min · tsc ✓')
    expect((await ui.find({ type: 'Text', text: /1 hecho: tsc/ }))?.text).toBe('hace 5 min · 1 hecho: tsc ✓')
    expect((await ui.find({ type: 'Text', text: /ISSUES SIN REVISAR/ }))?.text).toBe('ISSUES SIN REVISAR · 1')
    expect(await ui.find({ type: 'Link' })).toBeTruthy()
    await ui.unmount()
  }
})
