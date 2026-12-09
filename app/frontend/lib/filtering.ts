import type { Card, IceMode, Solution } from '@/types'
import type { Filter } from '@/components/rumo/filter-bar'
import { SITUATIONS, decision, involves, plain, solScore } from './rumo'

// modeOf: o modo ICE do projeto de cada card (na visão "Todos os projetos" eles variam).
type Lookup = { areaName: (id: number | null) => string; memberName: (id: number) => string; modeOf: (c: Card) => IceMode; today: string }

const vals = (filters: Filter[], t: Filter['t']) => filters.filter((f) => f.t === t).map((f) => f.v)

export function passSol(c: Card, s: Solution, filters: Filter[], text: string, l: Lookup) {
  const w = plain(text).trim()
  const sit = vals(filters, 'sit') as (keyof typeof SITUATIONS)[]
  const dec = vals(filters, 'nota')
  const words = [c.title, l.areaName(c.areaId), l.areaName(c.execAreaId), s.title, ...s.assigneeIds.map(l.memberName), ...s.steps.map((st) => st.title)].join(' ')
  return (
    (!sit.length || sit.some((k) => SITUATIONS[k](c, s, l.today))) &&
    (!dec.length || dec.includes(decision(solScore(s, l.modeOf(c)), l.modeOf(c)))) &&
    (!w || plain(words).includes(w))
  )
}

export function passCard(c: Card, filters: Filter[], text: string, l: Lookup) {
  const ok = (t: Filter['t'], fn: (v: string) => boolean) => !vals(filters, t).length || vals(filters, t).some(fn)
  const deep = vals(filters, 'sit').length || vals(filters, 'nota').length
  const w = plain(text).trim()
  return (
    // Área do problema e área que executa são filtros separados.
    ok('area', (v) => String(c.areaId) === v) &&
    ok('exec', (v) => String(c.execAreaId) === v) &&
    ok('etapa', (v) => String(c.stage) === v) &&
    ok('pessoa', (v) => c.ownerId === Number(v) || c.solutions.some((s) => involves(s, Number(v)))) &&
    (deep
      ? c.solutions.some((s) => passSol(c, s, filters, text, l))
      : !w || plain([c.title, c.impact, l.areaName(c.areaId)].join(' ')).includes(w) || c.solutions.some((s) => passSol(c, s, filters, text, l)))
  )
}
