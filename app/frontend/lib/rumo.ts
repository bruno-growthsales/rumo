// Regras de domínio usadas nas telas. Espelham app/models (Ice, Card, Solution).
// Funções devolvem chaves; o texto vem de useI18n().
import type { Card, Color, Decision, IceMode, Member, Moscow, Prio, Project, Quadrant, Scores, Solution, Sub } from '@/types'
import type { I18n, Key } from './i18n'

export const CANCELED = 5
export const STAGE_KEYS = ['idea', 'planning', 'executing', 'measuring', 'finished', 'canceled'] as const
export const DECISIONS: Decision[] = ['start', 'wait', 'skip', 'none']

export const day = (iso: string) => Math.round(Date.parse(iso.slice(0, 10) + 'T00:00:00Z') / 864e5)
export const pc = (n: number) => `${Math.max(0, Math.min(100, n))}%`
export const plain = (t?: string | null) => String(t || '').toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '')
export const num = (t?: string | null) => {
  const m = String(t || '').replace(/\.(?=\d{3})/g, '').match(/\d+(?:[,.]\d+)?/)
  return m ? parseFloat(m[0].replace(',', '.')) : null
}

export function iceScore(v: number[], mode: IceMode) {
  const x = v[0] * v[1] * v[2]
  if (!x) return 0
  return mode === 'media' ? Math.round(((v[0] + v[1] + v[2]) / 3) * 100) / 100 : x
}

// Nota no método do projeto (Prioritization#score). Sem algum campo do método, zero.
export function score(v: Scores, p: Prio) {
  const [impact, confidence, ease] = v.ice
  if (p.method === 'matrix') return impact && ease ? impact * ease : 0
  if (p.method === 'rice') {
    const reach = v.reach ?? 0
    const effort = v.effort ?? 0
    return reach > 0 && impact && confidence && effort > 0 ? Math.round(((reach * impact * (confidence / 10)) / effort) * 10) / 10 : 0
  }
  if (p.method === 'wsjf') {
    const delay = [impact, v.urgency ?? 0, v.riskReduction ?? 0]
    const effort = v.effort ?? 0
    return delay.every(Boolean) && effort > 0 ? Math.round((delay.reduce((a, b) => a + b, 0) / effort) * 10) / 10 : 0
  }
  if (p.method === 'moscow') return v.moscow ? MOSCOW.length - MOSCOW.indexOf(v.moscow) : 0
  return iceScore(v.ice, p.mode)
}
// MoSCoW: categorias da mais forte para a mais fraca. Sem nota numérica: a "nota" é a posição
// da categoria (must 4 ... wont 1), só para ordenar e escolher a melhor ideia.
export const MOSCOW: Moscow[] = ['must', 'should', 'could', 'wont']
export const MOSCOW_DECISION: Record<Moscow, Decision> = { must: 'start', should: 'wait', could: 'wait', wont: 'skip' }
// Métodos que decidem pela posição da nota no projeto (terços).
const RANKED: Prio['method'][] = ['rice', 'wsjf']
// Quadrante da matriz Impacto × Esforço: corte em 6 (facilidade alta = esforço baixo).
export const MATRIX_CUT = 6
export function quadrant(v: Scores): Quadrant | null {
  const [impact, , ease] = v.ice
  if (!impact || !ease) return null
  return impact >= MATRIX_CUT ? (ease >= MATRIX_CUT ? 'quick_win' : 'big_bet') : ease >= MATRIX_CUT ? 'filler' : 'avoid'
}
export const QUADRANT_DECISION: Record<Quadrant, Decision> = { quick_win: 'start', big_bet: 'wait', filler: 'wait', avoid: 'skip' }
// Decisão da nota: ICE por faixas fixas, RICE e WSJF pela posição no projeto (cuts). A matriz decide
// pelo quadrante e o MoSCoW pela categoria (use decide com os campos).
export const decision = (n: number, p: Prio): Decision => {
  if (!n) return 'none'
  // RICE/WSJF sem outras notas no projeto: a ideia está sozinha no terço de cima.
  if (RANKED.includes(p.method)) return !p.cuts ? 'start' : n >= p.cuts[0] ? 'start' : n >= p.cuts[1] ? 'wait' : 'skip'
  const ice = p.method === 'ice' ? p.mode : 'produto'
  return n >= (ice === 'media' ? 7 : 500) ? 'start' : n >= (ice === 'media' ? 5 : 250) ? 'wait' : 'skip'
}
export const decide = (v: Scores, p: Prio): Decision => {
  if (p.method === 'moscow') return v.moscow ? MOSCOW_DECISION[v.moscow] : 'none'
  if (p.method !== 'matrix') return decision(score(v, p), p)
  const q = quadrant(v)
  return q ? QUADRANT_DECISION[q] : 'none'
}
// No MoSCoW, a letra da categoria (M, S, C, W), que é o próprio nome do método.
export const nota = (n: number, p: Prio, locale = 'pt-BR') =>
  !n
    ? '–'
    : p.method === 'moscow'
      ? (MOSCOW[MOSCOW.length - n]?.[0].toUpperCase() ?? '–')
      : p.method === 'ice' && p.mode === 'media'
      ? n.toLocaleString(locale, { minimumFractionDigits: 1, maximumFractionDigits: 1 })
      : n.toLocaleString(locale, { maximumFractionDigits: 1 })
// A conta da nota, para a dica: "8 · 8 · 8 = 8,0", "500 × 8 × 70% ÷ 2 = 1.400", "8 × 6 = 48",
// "(8 + 6 + 3) ÷ 2 = 8,5". O MoSCoW não tem conta.
export const scoreText = (v: Scores, p: Prio, locale = 'pt-BR') => {
  const n = score(v, p)
  if (!n || p.method === 'moscow') return ''
  const [impact, confidence, ease] = v.ice
  const parts =
    p.method === 'rice'
      ? `${(v.reach ?? 0).toLocaleString(locale)} × ${impact} × ${confidence * 10}% ÷ ${(v.effort ?? 0).toLocaleString(locale)}`
      : p.method === 'matrix'
        ? `${impact} × ${ease}`
        : p.method === 'wsjf'
          ? `(${impact} + ${v.urgency} + ${v.riskReduction}) ÷ ${(v.effort ?? 0).toLocaleString(locale)}`
        : v.ice.join(p.mode === 'media' ? ' · ' : ' × ')
  return `${parts} = ${nota(n, p, locale)}`
}

export const solScore = (s: Scores, p: Prio) => score(s, p)
// A nota do card é a da melhor ideia (inclusive as já usadas); a decisão, a dela.
export const bestOf = (c: Card, p: Prio) => c.solutions.reduce<Solution | null>((best, s) => (!best || score(s, p) > score(best, p) ? s : best), null)
export const cardScore = (c: Card, p: Prio) => Math.max(0, ...c.solutions.map((s) => solScore(s, p)))
export const cardDecision = (c: Card, p: Prio): Decision => {
  const best = bestOf(c, p)
  return best ? decide(best, p) : 'none'
}
// Empate: mais confiança primeiro; no MoSCoW (sem confiança), a ordem manual das ideias.
const tie = (a: Solution, b: Solution, p: Prio) => (p.method === 'moscow' ? a.position - b.position : b.ice[1] - a.ice[1])
export const byRank = (p: Prio) => (a: Solution, b: Solution) => solScore(b, p) - solScore(a, p) || tie(a, b, p)
// Nota de 0 a 1, para ordenar juntos cards de projetos com métodos diferentes ("Todos os
// projetos"): ICE média vai até 10, produto até 1000, a matriz até 100, o MoSCoW até 4; RICE e
// WSJF não têm teto e usam o corte de começar como referência.
export const rankOf = (n: number, p: Prio) =>
  RANKED.includes(p.method) ? (p.cuts?.[0] ? n / (2 * p.cuts[0]) : 0) : n / (p.method === 'matrix' ? 100 : p.method === 'moscow' ? MOSCOW.length : p.mode === 'media' ? 10 : 1000)
// Ordena pares card/solução de projetos diferentes, cada um no método do seu projeto.
export const byRankAcross = (prioOf: (c: Card) => Prio) => (a: { c: Card; s: Solution }, b: { c: Card; s: Solution }) =>
  rankOf(solScore(b.s, prioOf(b.c)), prioOf(b.c)) - rankOf(solScore(a.s, prioOf(a.c)), prioOf(a.c)) || tie(a.s, b.s, prioOf(a.c))
export const byCardRank = (prioOf: (c: Card) => Prio) => (a: Card, b: Card) => rankOf(cardScore(b, prioOf(b)), prioOf(b)) - rankOf(cardScore(a, prioOf(a)), prioOf(a))

// Ideias ainda não escolhidas (a usada virou subtarefa).
export const ideasOf = (c: Card) => c.solutions.filter((s) => !s.inUse)
// Onde as ideias aparecem: nos problemas até o Planejamento (até decidir); nas tarefas, só com
// nota ligada no próprio card (ou se ele já tem ideias).
export const showsIdeas = (c: Card) => (c.task ? c.iceEnabled === true || ideasOf(c).length > 0 : c.stage < 2)
// Subtarefas diretas (não canceladas) e as que faltam fazer.
export const used = (c: Card) => c.subtasks
export const openSubs = (c: Card) => c.subtasks.filter((s) => !s.done)
// Prazo que vale (Card#due_on): o do card ou o mais próximo das subtarefas abertas.
export const dueOf = (c: Card) => c.dueOn ?? undefined
// Mesma regra de Card#progress: subtarefas não canceladas, feitas ao finalizar.
export const progress = (c: Card): [number, number] => [c.childrenDone, c.childrenTotal]
// Nota da subtarefa (a da ideia de origem).
export const subScore = (s: Sub, p: Prio) => (s.idea ? score(s.idea, p) : 0)
// Filhos de um card, na ordem do quadro.
export const childrenOf = (cards: Card[], id: number) => cards.filter((x) => x.parentId === id).sort((a, b) => a.position - b.position || a.id - b.id)
// Raízes da tela: sem pai ou com o pai fora da lista (filtrado ou cancelado).
export const rootsOf = (cards: Card[]) => {
  const ids = new Set(cards.map((c) => c.id))
  return cards.filter((c) => !c.parentId || !ids.has(c.parentId))
}
// Do pai mais próximo até a raiz (para o caminho "Pai › Filho").
export const ancestorsOf = (cards: Card[], c: Card) => {
  const list: Card[] = []
  let p = c.parentId ? cards.find((x) => x.id === c.parentId) : undefined
  while (p && !list.includes(p) && p.id !== c.id) {
    list.push(p)
    p = p.parentId ? cards.find((x) => x.id === p!.parentId) : undefined
  }
  return list
}
// Subtarefa em andamento: aberta, num card em Planejamento/Executando (tarefas: antes de Finalizado).
export const doingSub = (c: Card, s: Sub) => !s.done && (c.task ? c.stage < 4 : c.stage === 1 || c.stage === 2)
export const lateSub = (c: Card, s: Sub, today: string) => (c.task || c.stage === 2) && doingSub(c, s) && !!s.dueOn && s.dueOn < today
export const missing = (c: Card) => c.requirements.filter((r) => !r.ok)
export const involves = (s: Sub, id: number) => s.ownerId === id

// Situações do filtro. Dentro do mesmo tipo vale qualquer um; tipos diferentes se somam.
// Valem para cada subtarefa (s); "fila" é do card: ideias esperando a decisão.
export const inQueue = (c: Card) => c.stage < 2 && ideasOf(c).length > 0
export const SITUATIONS: Record<'atrasado' | 'sem' | 'travado' | 'uso' | 'fila', (c: Card, s: Sub | null, today: string) => boolean> = {
  atrasado: (c, s, today) => !!s && lateSub(c, s, today),
  sem: (c, s) => !!s && doingSub(c, s) && (!s.ownerId || !s.dueOn),
  travado: (c, s) => !!s && doingSub(c, s) && s.blocked,
  uso: (c, s) => !!s && doingSub(c, s),
  fila: (c) => inQueue(c),
}

// Nome da etapa: o personalizado do projeto ou a tradução padrão.
export const stageName = (i18n: I18n, project: Pick<Project, 'board'> | null, n: number) =>
  (n < 5 && project?.board.stages[n]?.name) || i18n.t(`stages.${STAGE_KEYS[n]}` as Key)

// Nome da coluna da lista: o personalizado do projeto ou a tradução padrão.
export const columnName = (i18n: I18n, project: Pick<Project, 'board'> | null, id: string) =>
  project?.board.columnNames[id] || i18n.t(`list.columns.${id}` as Key)

export const reqText = (i18n: I18n, r: Card['requirements'][number]) => i18n.t(`req.${r.key}` as Key, { date: i18n.fmt(r.params.date) })

export const COLORS: Record<Color, { bg: string; fg: string; dot: string }> = {
  cinza: { bg: 'var(--paper-4)', fg: 'var(--ink-3)', dot: 'var(--muted-2)' },
  azul: { bg: 'var(--blue-bg)', fg: 'var(--info)', dot: 'var(--info)' },
  dourado: { bg: 'var(--warn-50)', fg: 'var(--warn-fg)', dot: 'var(--folder)' },
  verde: { bg: 'var(--ok-50)', fg: 'var(--ok-fg)', dot: 'var(--ok)' },
  terracota: { bg: 'var(--terra-100)', fg: 'var(--terra-2)', dot: 'var(--terra)' },
  preto: { bg: 'var(--ink)', fg: 'var(--paper)', dot: 'var(--ink)' },
}
export const DECISION_COLOR: Record<Decision, Color> = { start: 'verde', wait: 'dourado', skip: 'terracota', none: 'cinza' }

export const memberMap = (members: Member[]) => new Map(members.map((m) => [m.id, m]))

// Pendências na ordem de urgência (fila "Resolver pendências"). Mesma regra do
// protótipo: atraso e trava primeiro, depois o que falta, depois o que está pronto.
export type Pending = { id: number; key: 'late' | 'blocked' | 'loose' | 'measureOver' | 'readyMeasure' | 'planReady' | 'planIncomplete' | 'noScore' | 'toStart'; date?: string }
// Quem resolve cada pendência: atraso e impedimento são de quem faz (pessoas da
// solução ou responsável pelo card); o resto pede mover, planejar ou dar nota,
// que é de quem participa do card ou gere o projeto (o mesmo que Card#canMove).
export const canAct = (c: Card, key: Pending['key'], me: number) =>
  key === 'late' || key === 'blocked' ? c.ownerId === me || openSubs(c).some((s) => involves(s, me)) : c.canMove
export type QueueScope = 'mine' | 'all'
// me: só as pendências em que essa pessoa pode agir (fila "Minhas").
export function pendings(cards: Card[], prioOf: (c: Card) => Prio, today: string, scoredOf: (c: Card) => boolean = () => true, me?: number): Pending[] {
  const missing = (c: Card) => c.requirements.some((r) => !r.ok)
  const why = (c: Card): [number, Pending['key'], string?] | null => {
    const p = prioOf(c)
    const due = dueOf(c)
    // Subtarefa é item da lista do card de cima: só o atraso vira pendência.
    if (c.parentId) return c.stage < 4 && c.dueDate && c.dueDate < today ? [0, 'late', c.dueDate] : null
    if (c.stage === 2 && due && openSubs(c).length && due < today) return [0, 'late', due]
    if (c.stage === 2 && openSubs(c).some((x) => x.blocked)) return [0, 'blocked']
    if (c.stage === 2 && openSubs(c).some((x) => !x.ownerId || !x.dueOn)) return [1, 'loose']
    if (c.stage === 3 && c.measureEnd && c.measureEnd <= today) return [1, 'measureOver']
    if (c.stage === 2 && !missing(c)) return [2, 'readyMeasure']
    if (c.stage === 1) return missing(c) ? [3, 'planIncomplete'] : [2, 'planReady']
    if (c.dueDate && c.stage < 4 && c.dueDate < today) return [0, 'late', c.dueDate]
    if (!scoredOf(c)) return null
    if (c.stage === 0 && !cardScore(c, p)) return [4, 'noScore']
    if (c.stage === 0 && cardDecision(c, p) === 'start') return [5, 'toStart']
    return null
  }
  return cards
    .map((c) => ({ c, w: why(c) }))
    .filter((x): x is { c: Card; w: [number, Pending['key'], string?] } => !!x.w && (me === undefined || canAct(x.c, x.w[1], me)))
    .sort((a, b) => a.w[0] - b.w[0] || byCardRank(prioOf)(a.c, b.c))
    .map(({ c, w }) => ({ id: c.id, key: w[1], date: w[2] }))
}

// Abre a fila de pendências de qualquer lugar (sino, busca, atalho).
export const QUEUE_EVENT = 'rumo:queue'
export const openQueue = () => window.dispatchEvent(new Event(QUEUE_EVENT))
// Abertura rápida (tecla o): busca só cards e abre o escolhido no modal rápido, sem sair da tela.
export const FINDER_EVENT = 'rumo:finder'
export const openFinder = () => window.dispatchEvent(new Event(FINDER_EVENT))
