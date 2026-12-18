// Regras de domínio usadas nas telas. Espelham app/models (Ice, Card, Solution).
// Funções devolvem chaves; o texto vem de useI18n().
import type { Card, Color, Decision, IceMode, Member, Project, Solution, Sub } from '@/types'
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
export const nota = (n: number, mode: IceMode, locale = 'pt-BR') =>
  !n ? '–' : mode === 'media' ? n.toLocaleString(locale, { minimumFractionDigits: 1, maximumFractionDigits: 1 }) : String(n)
export const decision = (n: number, mode: IceMode): Decision =>
  !n ? 'none' : n >= (mode === 'media' ? 7 : 500) ? 'start' : n >= (mode === 'media' ? 5 : 250) ? 'wait' : 'skip'
export const iceText = (v: number[], mode: IceMode, locale = 'pt-BR') =>
  v[0] * v[1] * v[2] ? `${v.join(mode === 'media' ? ' · ' : ' × ')} = ${nota(iceScore(v, mode), mode, locale)}` : ''

export const solScore = (s: Solution, mode: IceMode) => iceScore(s.ice, mode)
export const cardScore = (c: Card, mode: IceMode) => Math.max(0, ...c.solutions.map((s) => solScore(s, mode)))
export const byRank = (mode: IceMode) => (a: Solution, b: Solution) => solScore(b, mode) - solScore(a, mode) || b.ice[1] - a.ice[1]
// Nota de 0 a 1, para ordenar juntos cards de projetos com modos ICE diferentes
// ("Todos os projetos"): média vai até 10, produto até 1000.
export const rankOf = (n: number, mode: IceMode) => n / (mode === 'media' ? 10 : 1000)
// Ordena pares card/solução de projetos diferentes, cada um no modo do seu projeto.
export const byRankAcross = (modeOf: (c: Card) => IceMode) => (a: { c: Card; s: Solution }, b: { c: Card; s: Solution }) =>
  rankOf(solScore(b.s, modeOf(b.c)), modeOf(b.c)) - rankOf(solScore(a.s, modeOf(a.c)), modeOf(a.c)) || b.s.ice[1] - a.s.ice[1]
export const byCardRank = (modeOf: (c: Card) => IceMode) => (a: Card, b: Card) => rankOf(cardScore(b, modeOf(b)), modeOf(b)) - rankOf(cardScore(a, modeOf(a)), modeOf(a))

// Ideias ainda não escolhidas (a usada virou subtarefa).
export const ideasOf = (c: Card) => c.solutions.filter((s) => !s.inUse)
// Onde as ideias aparecem: nos problemas até o Planejamento (até decidir); nas tarefas, só com
// ICE ligado no próprio card (ou se ele já tem ideias).
export const showsIdeas = (c: Card) => (c.task ? c.iceEnabled === true || ideasOf(c).length > 0 : c.stage < 2)
// Subtarefas diretas (não canceladas) e as que faltam fazer.
export const used = (c: Card) => c.subtasks
export const openSubs = (c: Card) => c.subtasks.filter((s) => !s.done)
// Prazo que vale (Card#due_on): o do card ou o mais próximo das subtarefas abertas.
export const dueOf = (c: Card) => c.dueOn ?? undefined
// Mesma regra de Card#progress: subtarefas não canceladas, feitas ao finalizar.
export const progress = (c: Card): [number, number] => [c.childrenDone, c.childrenTotal]
// Nota da subtarefa (a da ideia de origem).
export const subScore = (s: Sub, mode: IceMode) => (s.ice ? iceScore(s.ice, mode) : 0)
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
export function pendings(cards: Card[], modeOf: (c: Card) => IceMode, today: string, iceOf: (c: Card) => boolean = () => true, me?: number): Pending[] {
  const missing = (c: Card) => c.requirements.some((r) => !r.ok)
  const why = (c: Card): [number, Pending['key'], string?] | null => {
    const mode = modeOf(c)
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
    if (!iceOf(c)) return null
    if (c.stage === 0 && !cardScore(c, mode)) return [4, 'noScore']
    if (c.stage === 0 && decision(cardScore(c, mode), mode) === 'start') return [5, 'toStart']
    return null
  }
  return cards
    .map((c) => ({ c, w: why(c) }))
    .filter((x): x is { c: Card; w: [number, Pending['key'], string?] } => !!x.w && (me === undefined || canAct(x.c, x.w[1], me)))
    .sort((a, b) => a.w[0] - b.w[0] || byCardRank(modeOf)(a.c, b.c))
    .map(({ c, w }) => ({ id: c.id, key: w[1], date: w[2] }))
}

// Abre a fila de pendências de qualquer lugar (sino, busca, atalho).
export const QUEUE_EVENT = 'rumo:queue'
export const openQueue = () => window.dispatchEvent(new Event(QUEUE_EVENT))
