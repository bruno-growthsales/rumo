// Regras de domínio usadas nas telas. Espelham app/models (Ice, Card, Solution).
import type { Card, IceMode, Member, Solution, Color } from '@/types'

export const CANCELED = 5
export const MONTHS = ['jan', 'fev', 'mar', 'abr', 'mai', 'jun', 'jul', 'ago', 'set', 'out', 'nov', 'dez']
export const DECISIONS = ['Iniciar', 'Aguardar', 'Não fazer', 'Sem nota'] as const
export type Decision = (typeof DECISIONS)[number]

export const day = (iso: string) => Math.round(Date.parse(iso.slice(0, 10) + 'T00:00:00Z') / 864e5)
export const fmt = (iso?: string | null) => (iso ? `${Number(iso.slice(8, 10))} ${MONTHS[Number(iso.slice(5, 7)) - 1]}` : '')
export const range = (a?: string | null, b?: string | null) => {
  if (!a || a === b) return fmt(b)
  if (!b) return 'desde ' + fmt(a)
  if (a.slice(0, 7) === b.slice(0, 7)) return `${Number(a.slice(8, 10))} a ${fmt(b)}`
  return `${fmt(a)} a ${fmt(b)}`
}
export const plural = (n: number, one: string, many: string) => `${n} ${n === 1 ? one : many}`
export const pc = (n: number) => `${Math.max(0, Math.min(100, n))}%`
export const plain = (t?: string | null) => String(t || '').toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '')
export const num = (t?: string | null) => {
  const m = String(t || '').replace(/\.(?=\d{3})/g, '').match(/\d+(?:,\d+)?/)
  return m ? parseFloat(m[0].replace(',', '.')) : null
}

export function iceScore(v: number[], mode: IceMode) {
  const x = v[0] * v[1] * v[2]
  if (!x) return 0
  return mode === 'media' ? Math.round(((v[0] + v[1] + v[2]) / 3) * 100) / 100 : x
}
export const nota = (n: number, mode: IceMode) => (!n ? '–' : mode === 'media' ? n.toFixed(1).replace('.', ',') : String(n))
export const priority = (n: number, mode: IceMode): Decision =>
  !n ? 'Sem nota' : n >= (mode === 'media' ? 7 : 500) ? 'Iniciar' : n >= (mode === 'media' ? 5 : 250) ? 'Aguardar' : 'Não fazer'
export const iceText = (v: number[], mode: IceMode) => (v[0] * v[1] * v[2] ? `${v.join(mode === 'media' ? ' · ' : ' × ')} = ${nota(iceScore(v, mode), mode)}` : '')

export const solScore = (s: Solution, mode: IceMode) => iceScore(s.ice, mode)
export const cardScore = (c: Card, mode: IceMode) => Math.max(0, ...c.solutions.map((s) => solScore(s, mode)))
export const byRank = (mode: IceMode) => (a: Solution, b: Solution) => solScore(b, mode) - solScore(a, mode) || b.ice[1] - a.ice[1]

export const used = (c: Card) => c.solutions.filter((s) => s.inUse)
export const openSols = (c: Card) => used(c).filter((s) => !s.done)
export const dueOf = (c: Card) => {
  const list = openSols(c).length ? openSols(c) : used(c)
  return list.map((s) => s.effectiveDue).filter(Boolean).sort()[0] as string | undefined
}
export const progress = (c: Card): [number, number] => {
  const parts = used(c).flatMap((s) => (s.steps.length ? s.steps : [s]))
  return [parts.filter((x) => x.done).length, parts.length]
}
export const doingSol = (c: Card, s: Solution) => s.inUse && !s.done && (c.stage === 1 || c.stage === 2)
export const lateSol = (c: Card, s: Solution, today: string) => c.stage === 2 && doingSol(c, s) && !!s.effectiveDue && s.effectiveDue < today
export const missing = (c: Card) => c.requirements.filter((r) => !r.ok).map((r) => r.label)
export const involves = (s: Solution, id: number) => s.assigneeIds.includes(id) || s.steps.some((st) => st.assigneeIds.includes(id))
export const cardInvolves = (c: Card, id: number) => c.ownerId === id || c.solutions.some((s) => involves(s, id))

// Situações do filtro. Dentro do mesmo tipo vale qualquer um; tipos diferentes se somam.
export const SITUATIONS: Record<string, [string, (c: Card, s: Solution, today: string) => boolean]> = {
  atrasado: ['Atrasado', lateSol],
  sem: ['Sem responsável ou prazo', (c, s) => doingSol(c, s) && (!s.assigneeIds.length || !s.effectiveDue)],
  travado: ['Travado', (c, s) => doingSol(c, s) && s.blocked],
  uso: ['Em uso', (c, s) => doingSol(c, s)],
  fila: ['Na fila', (c, s) => !s.inUse && !s.done && c.stage < 3],
}

// Pendência mais urgente do card: [prioridade, texto]. Menor = mais urgente.
export function todo(c: Card, today: string, mode: IceMode): [number, string] | null {
  if (c.stage === 0 && !cardScore(c, mode)) return [4, 'Sem ideia com nota']
  if (c.stage === 0 && priority(cardScore(c, mode), mode) === 'Iniciar') return [5, 'Tem ideia pra iniciar']
  if (c.stage === 1) return missing(c).length ? [3, 'Plano incompleto'] : [2, 'Plano pronto pra executar']
  if (c.stage === 2) {
    const due = dueOf(c)
    if (openSols(c).some((s) => s.blocked)) return [0, 'Solução travada']
    if (due && openSols(c).length && due < today) return [0, 'Solução atrasada desde ' + fmt(due)]
    if (openSols(c).some((s) => !s.assigneeIds.length || !s.effectiveDue)) return [1, 'Solução em uso sem responsável ou prazo']
    if (!missing(c).length) return [2, 'Tudo concluído, pronto pra medir']
  }
  if (c.stage === 3 && c.measureEnd && c.measureEnd <= today) return [1, 'Medição encerrada, falta o resultado']
  return null
}

export const COLORS: Record<Color, { bg: string; fg: string; dot: string; label: string }> = {
  cinza: { bg: 'var(--paper-4)', fg: 'var(--ink-3)', dot: 'var(--muted-2)', label: 'Cinza' },
  azul: { bg: 'var(--blue-bg)', fg: 'var(--info)', dot: 'var(--info)', label: 'Azul' },
  dourado: { bg: 'var(--warn-50)', fg: 'var(--warn-fg)', dot: 'var(--folder)', label: 'Dourado' },
  verde: { bg: 'var(--ok-50)', fg: 'var(--ok-fg)', dot: 'var(--ok)', label: 'Verde' },
  terracota: { bg: 'var(--terra-100)', fg: 'var(--terra-2)', dot: 'var(--terra)', label: 'Terracota' },
  preto: { bg: 'var(--ink)', fg: 'var(--paper)', dot: 'var(--ink)', label: 'Preto' },
}
export const DECISION_COLOR: Record<Decision, Color> = { Iniciar: 'verde', Aguardar: 'dourado', 'Não fazer': 'terracota', 'Sem nota': 'cinza' }

export const memberMap = (members: Member[]) => new Map(members.map((m) => [m.id, m]))
export const names = (ids: number[], members: Map<number, Member>) =>
  ids.map((id) => members.get(id)?.name).filter(Boolean).join(', ')
