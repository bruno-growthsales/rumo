import type { Card, IceMode, Sub } from '@/types'
import type { Filter } from '@/components/rumo/filter-bar'
import { SITUATIONS, decision, iceScore, involves, plain } from './rumo'

// modeOf: o modo ICE do projeto de cada card (na visão "Todos os projetos" eles variam).
type Lookup = { areaName: (id: number | null) => string; memberName: (id: number) => string; modeOf: (c: Card) => IceMode; today: string }

const vals = (filters: Filter[], t: Filter['t']) => filters.filter((f) => f.t === t).map((f) => f.v)

// Subtarefa (ou o próprio card, quando s é null) que passa pelos filtros de situação e nota.
export function passSub(c: Card, s: Sub | null, filters: Filter[], text: string, l: Lookup) {
  const w = plain(text).trim()
  const sit = vals(filters, 'sit') as (keyof typeof SITUATIONS)[]
  const dec = vals(filters, 'nota')
  // Nota: a da ideia de origem da subtarefa; sem subtarefa, a melhor ideia do card.
  const ice = s?.ice ?? null
  const best = Math.max(0, ...c.solutions.map((x) => iceScore(x.ice, l.modeOf(c))))
  const score = s ? (ice ? iceScore(ice, l.modeOf(c)) : 0) : best
  const words = [c.title, l.areaName(c.areaId), l.areaName(c.execAreaId), s?.title ?? '', s?.ownerId ? l.memberName(s.ownerId) : ''].join(' ')
  return (
    (!sit.length || sit.some((k) => SITUATIONS[k](c, s, l.today))) &&
    (!dec.length || dec.includes(decision(score, l.modeOf(c)))) &&
    (!w || plain(words).includes(w))
  )
}

export function passCard(c: Card, filters: Filter[], text: string, l: Lookup) {
  const ok = (t: Filter['t'], fn: (v: string) => boolean) => !vals(filters, t).length || vals(filters, t).some(fn)
  const deep = vals(filters, 'sit').length || vals(filters, 'nota').length
  const w = plain(text).trim()
  const parts: (Sub | null)[] = [null, ...c.subtasks]
  return (
    // Área do problema e área que executa são filtros separados.
    ok('area', (v) => String(c.areaId) === v) &&
    ok('exec', (v) => String(c.execAreaId) === v) &&
    ok('etapa', (v) => String(c.stage) === v) &&
    ok('pessoa', (v) => c.ownerId === Number(v) || c.subtasks.some((s) => involves(s, Number(v)))) &&
    (deep
      ? parts.some((s) => passSub(c, s, filters, text, l))
      : !w || plain([c.title, c.impact, l.areaName(c.areaId)].join(' ')).includes(w) || c.subtasks.some((s) => passSub(c, s, filters, text, l)))
  )
}
