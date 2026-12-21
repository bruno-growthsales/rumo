import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { Head, router, usePage } from '@inertiajs/react'
import { toast } from 'sonner'
import type { Card, CardHistory, Color, CreatableProject, Permission, Project, Solution, View } from '@/types'
import { AppShell, PageHeading } from '@/layouts/app-shell'
import { ProjectContext, makeScopes, makeStage, type Ctx } from '@/components/rumo/context'
import { FilterBar, type Filter } from '@/components/rumo/filter-bar'
import { CardDrawer } from '@/components/rumo/card-drawer'
import { SolutionEditor } from '@/components/rumo/solution-editor'
import { QuickCard } from '@/components/rumo/quick-card'
import { NewProblem } from '@/components/rumo/new-problem'
import { SkipDialog, type Skip } from '@/components/rumo/skip-dialog'
import { CommandSearch } from '@/components/rumo/command-search'
import { Board, type Order } from '@/components/rumo/views/board'
import { ListView } from '@/components/rumo/views/list'
import { Decide } from '@/components/rumo/views/decide'
import { Execute } from '@/components/rumo/views/execute'
import { Measure } from '@/components/rumo/views/measure'
import { Bi } from '@/components/rumo/views/bi'
import { Team, teamOf } from '@/components/rumo/views/team'
import { Gantt, ganttAnswer } from '@/components/rumo/views/gantt'
import { Segmented } from '@/components/rumo/segmented'
import { Switch } from '@/components/ui/switch'
import { Label } from '@/components/ui/label'
import { Button } from '@/components/ui/button'
import { ListChecks } from 'lucide-react'
import { BoardEditorDialog } from '@/components/rumo/board-editor'
import { api } from '@/lib/actions'
import { passCard } from '@/lib/filtering'
import { useI18n } from '@/lib/i18n'
import { modKey, type Shortcut } from '@/lib/shortcuts'
import { QUEUE_EVENT, byRankAcross, openFinder, cardScore, doingSub, ideasOf, lateSub, nota, pendings, solScore, type Pending, type QueueScope } from '@/lib/rumo'

type Props = {
  view: View
  // Só em "Todos os projetos": os projetos escolhidos para juntar (vazio = todos).
  combined?: number[]
  permission: Permission
  project: Project
  openCardId: number | null
  history?: CardHistory
  createIn?: CreatableProject[]
  today: string
  boardOptions: { stageColors: Color[]; listColumns: string[] }
}

const VIA: Record<View, string> = { quadro: 'board', decidir: 'decide', fazer: 'do', medir: 'measure', bi: 'bi', equipe: 'team', cronograma: 'gantt' }
const stored = <T extends string>(key: string, fallback: T) => (localStorage.getItem(key) as T) || fallback
// Filtros valem em todas as telas do projeto enquanto a aba do navegador estiver aberta.
// Na visão "Todos os projetos" a chave é "todos".
const filterKey = (projectId: number | 'todos') => `rumo:filters:${projectId}`
const savedFilters = (projectId: number | 'todos'): { filters: Filter[]; text: string } => {
  try {
    return JSON.parse(sessionStorage.getItem(filterKey(projectId)) || '') || { filters: [], text: '' }
  } catch {
    return { filters: [], text: '' }
  }
}
export const VIEW_PATH = (base: string, v: View) => (v === 'quadro' ? base : `${base}/${v}`)

export default function ProjectShow({ view, combined = [], permission, project, openCardId, history = { logs: [], comments: [] }, createIn = [], today, boardOptions }: Props) {
  const page = usePage()
  const i18n = useI18n()
  const { t, fmt } = i18n
  const meId = page.props.auth!.user.id
  const [layout, setLayout] = useState<'kanban' | 'lista'>(() => stored('rumo:layout', 'kanban'))
  const [order, setOrder] = useState<Order>(() => stored('rumo:order', 'score'))
  // Quadro: só cards raiz (padrão) ou também os cards filhos.
  const [nested, setNested] = useState(() => localStorage.getItem('rumo:nested') === '1')
  // "Todos os projetos" reaproveita esta página com um projeto virtual (AllProjectsSnapshot):
  // URLs das telas em /projects/todos, e Configurações vão para um projeto de verdade.
  const all = !!project.all
  const key = all ? 'todos' : project.id
  const base = all ? '/projects/todos' : `/projects/${project.id}`
  const settingsId = project.projects?.[0]?.id ?? project.id
  const [filters, setFilters] = useState<Filter[]>(() => savedFilters(key).filters)
  const [text, setText] = useState(() => savedFilters(key).text)
  useEffect(() => sessionStorage.setItem(filterKey(key), JSON.stringify({ filters, text })), [key, filters, text])
  const [editing, setEditing] = useState<{ cardId: number; solutionId: number | null } | null>(null)
  const [newProblem, setNewProblem] = useState<string | null>(null)
  const [quick, setQuick] = useState<{ id: number; add: boolean } | null>(null)
  // Pular etapa no modo aviso: pede a justificativa do que fica para trás.
  const [skip, setSkip] = useState<Skip | null>(null)
  const [originId, setOriginId] = useState<number | null>(null)
  // Fila "Resolver pendências": passa card a card pelo modal rápido.
  const [queue, setQueue] = useState<{ items: Pending[]; i: number } | null>(null)
  // Fila "Minhas" (padrão: só o que a pessoa pode resolver) ou "Todas"; fica lembrada.
  const [queueScope, setQueueScope] = useState<QueueScope>(() => stored('rumo:queue', 'mine'))
  const scopes = useMemo(() => makeScopes(project, permission), [project, permission])
  const prioOf = useCallback((c: Card) => scopes.get(c.projectId)?.prio ?? project.prio, [scopes, project.prio])
  const scoredOf = useCallback((c: Card) => c.scored, [])
  const scoreOf = useCallback((c: Card) => (c.scored ? cardScore(c, prioOf(c)) : null), [prioOf])
  const taskOf = useCallback((c: Card) => (scopes.get(c.projectId)?.flow ?? project.flow) === 'tasks', [scopes, project.flow])
  // Nota em algum projeto ou card da tela (cada card pode ligar a sua).
  const anyIce = project.prioritization !== 'none' || project.cards.some((c) => c.scored)
  // Textos de resumo usam o método do projeto (ou o padrão, juntando projetos).
  const prio = project.prio

  useEffect(() => {
    const { moved, refused, quick: created } = page.flash
    // Desfazer a última mudança de etapa.
    if (moved) {
      const stage = makeStage(i18n, project)
      toast(t('flashMoved', { stage: stage(moved.to) }), { action: { label: t('undo'), onClick: () => api.move(moved.cardId, moved.from, 'board') } })
    }
    // Etapa recusada por requisito: o modal rápido mostra o que falta (como no design).
    // No modo aviso, o servidor pede justificativa para pular.
    if (refused?.reason) setSkip({ cardId: refused.cardId, to: refused.to, missing: refused.missing ?? [], via: VIA[view] })
    else if (refused) setQuick({ id: refused.cardId, add: false })
    // "Salvar e criar ideias": o card novo abre direto no modal rápido.
    if (created) setQuick({ id: created, add: true })
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [page.flash])

  // Desfazer cancelamento (volta para a etapa em que estava) e remoção de solução.
  useEffect(() => {
    const { canceled, removed } = page.flash
    if (canceled) toast.success(canceled.message, { duration: 8000, action: { label: t('undo'), onClick: () => api.reopen(canceled.cardId, 'card', true) } })
    if (removed) toast.success(removed.message, { duration: 8000, action: { label: t('undo'), onClick: () => api.restoreSolution(removed.solutionId, VIA[view]) } })
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [page.flash])

  const ctx: Ctx = useMemo(() => {
    const url = (cardId: number | null) => {
      const u = new URL(window.location.href)
      if (cardId) u.searchParams.set('card', String(cardId))
      else u.searchParams.delete('card')
      return u.pathname + u.search
    }
    const scopeOf = (c: Card) => scopes.get(c.projectId) ?? scopes.values().next().value!
    return {
      project,
      permission,
      all,
      base,
      scopeOf,
      prioOf,
      scoreOf,
      ice: anyIce,
      taskOf,
      tasks: project.flow === 'tasks',
      today,
      meId,
      i18n,
      stage: makeStage(i18n, project),
      members: new Map(project.members.map((m) => [m.id, m])),
      areas: new Map(project.areas.map((a) => [a.id, a])),
      via: VIA[view],
      openCard: (id) => router.visit(url(id), { preserveState: true, preserveScroll: true, only: ['openCardId', 'history'] }),
      editSolution: (card: Card, sol?: Solution | null) => setEditing({ cardId: card.id, solutionId: sol?.id ?? null }),
      quickCard: (id: number, add = false) => {
        setQueue(null)
        setQuick({ id, add })
      },
      newProblemFrom: permission.canCreate ? (id: number) => { setOriginId(id); setNewProblem('') } : undefined,
    }
    // i18n muda junto com o idioma
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [project, permission, scopes, prioOf, scoreOf, taskOf, all, base, today, meId, view, i18n.locale, anyIce])

  const lookup = { areaName: (id: number | null) => (id ? ctx.areas.get(id)?.name ?? '' : ''), memberName: (id: number) => ctx.members.get(id)?.name ?? '', prioOf, today }
  const live = project.cards.filter((c) => c.stage !== 5)
  const shown = live.filter((c) => passCard(c, filters, text, lookup))
  const canceled = project.cards.filter((c) => c.stage === 5)
  const openCard = project.cards.find((c) => c.id === openCardId) ?? null
  const siblings = openCard ? shown.filter((c) => c.stage === openCard.stage) : []
  const editCard = editing ? project.cards.find((c) => c.id === editing.cardId) ?? null : null
  const editSol = editCard && editing?.solutionId ? editCard.solutions.find((s) => s.id === editing.solutionId) ?? null : null
  const closeCard = () => {
    router.visit(window.location.pathname, { preserveState: true, preserveScroll: true, only: ['openCardId'] })
  }
  const start = useCallback((scope: QueueScope = queueScope) => {
    const open = project.cards.filter((c) => c.stage !== 5)
    const items = pendings(open, prioOf, today, scoredOf, scope === 'mine' ? meId : undefined)
    if (!items.length) {
      // Nada seu, mas há pendências dos outros: oferece ver todas.
      const others = scope === 'mine' && pendings(open, prioOf, today, scoredOf).length > 0
      return others ? toast(t('queue.noneMine'), { action: { label: t('queue.seeAll'), onClick: () => pickScope('all') } }) : toast(t('queue.none'))
    }
    setQueue({ items, i: 0 })
    setQuick({ id: items[0].id, add: false })
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [project.cards, prioOf, scoredOf, today, t, queueScope, meId])
  const pickScope = (scope: QueueScope) => {
    setQueueScope(scope)
    localStorage.setItem('rumo:queue', scope)
    start(scope)
  }
  useEffect(() => {
    const run = () => start()
    window.addEventListener(QUEUE_EVENT, run)
    return () => window.removeEventListener(QUEUE_EVENT, run)
  }, [start])
  // Card anterior/próximo da mesma coluna no painel aberto (os mesmos das setas do painel).
  // Fica num ref: o mapa de atalhos não muda a cada card aberto.
  const stepCard = useRef((_: number) => {})
  stepCard.current = (n) => {
    if (!openCard || siblings.length < 2) return
    const at = siblings.findIndex((x) => x.id === openCard.id)
    ctx.openCard(siblings[(at + n + siblings.length) % siblings.length].id)
  }
  // Atalhos desta tela (fora de campos de texto, como no design). As teclas das abas ficam no AppShell.
  const shortcuts = useMemo<Shortcut[]>(
    () => [
      { keys: ['/'], label: t('shortcuts.search'), run: () => document.querySelector<HTMLInputElement>('[role=search] input')?.focus() },
      ...(permission.canCreate ? [{ keys: ['n'], label: project.flow === 'tasks' ? t('nav.newTask') : t('nav.newProblem'), run: () => setNewProblem('') }] : []),
      { keys: ['p'], label: t('shortcuts.pending'), run: () => start() },
      // Abrir um card pelo título no modal rápido, sem sair da tela.
      { keys: ['o'], label: t('shortcuts.open'), run: openFinder },
      // Como no Gmail e no GitHub: j desce (próximo), k sobe (anterior).
      { keys: ['j'], label: t('shortcuts.nextCard'), run: () => stepCard.current(1), panel: true },
      { keys: ['k'], label: t('shortcuts.prevCard'), run: () => stepCard.current(-1), panel: true },
      { keys: [`${modKey()} K`], label: t('shortcuts.command') },
    ],
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [start, permission.canCreate, project.flow, i18n.locale],
  )
  const closeQuick = () => {
    setQuick(null)
    setQueue(null)
  }
  // n: +1 próxima (ou pular), -1 anterior. Passar da última encerra a fila.
  const stepQueue = (n: number) => {
    if (!queue) return
    const i = queue.i + n
    if (i < 0) return
    if (i >= queue.items.length) {
      closeQuick()
      return toast.success(t('queue.done'))
    }
    setQueue({ ...queue, i })
    setQuick({ id: queue.items[i].id, add: false })
  }
  // Quantas pendências a pessoa resolve agora (o número no botão da fila).
  const myPendings = pendings(live, prioOf, today, scoredOf, meId).length
  const queueItem = queue && quick?.id === queue.items[queue.i]?.id ? queue.items[queue.i] : null

  // Em andamento: subtarefas abertas; ideias: as que esperam decisão (até o Planejamento).
  const doing = live.flatMap((c) => c.subtasks.filter((s) => doingSub(c, s)).map((s) => ({ c, s })))
  const ideas = live.filter((c) => c.stage < 2).flatMap((c) => ideasOf(c).map((s) => ({ c, s }))).sort(byRankAcross(prioOf))
  const next = doing.filter((x) => x.s.dueOn).sort((a, b) => a.s.dueOn!.localeCompare(b.s.dueOn!))[0]
  const lates = doing.filter((x) => lateSub(x.c, x.s, today))
  const done = live.filter((c) => c.stage === 4)
  const hits = done.filter((c) => c.hit === 'hit').length
  const open = live.filter((c) => c.stage < 4)
  // Equipe: quantos cards em andamento, atrasados e parados (sem contar duas vezes).
  const teamAnswer = (): [string, string] => {
    if (view !== 'equipe') return [t('team.q'), '']
    const rows = teamOf(shown, ctx)
    const count = (k: 'doing' | 'late' | 'stale') => new Set(rows.flatMap((r) => r[k].map((c) => c.id))).size
    return [t('team.q'), rows.some((r) => r.open.length) ? t('team.a', { doing: count('doing'), late: count('late'), stale: count('stale') }) : t('team.empty')]
  }
  // Ajuda curta no ⓘ do subtítulo (como no design).
  const HELP: Partial<Record<View, string>> = {
    quadro: project.flow === 'tasks' ? undefined : t('help.board'),
    decidir:
      prio.method === 'rice' || prio.method === 'wsjf'
        ? t('help.decideRice')
        : prio.method === 'matrix'
          ? t('help.decideMatrix')
          : prio.method === 'moscow'
            ? t('help.decideMoscow')
            : t('help.decide', { start: nota(prio.mode === 'media' ? 7 : 500, prio, i18n.locale), wait: nota(prio.mode === 'media' ? 5 : 250, prio, i18n.locale) }),
    fazer: t('help.do', { date: fmt(today) }),
    medir: t('help.measure'),
    bi: t('help.bi'),
    equipe: t('team.help'),
    cronograma: t('gantt.help'),
  }
  const screens: Record<View, [string, string]> = {
    quadro: [t('screens.quadro.q'), open.length ? t('screens.quadro.a', { open: t('n.openProblems', { count: open.length }), doing: t('n.solutions', { count: doing.length }) }) : t('screens.quadro.empty')],
    decidir: [t('screens.decidir.q'), ideas.length ? (solScore(ideas[0].s, prioOf(ideas[0].c)) ? t('screens.decidir.a', { title: ideas[0].s.title }) : t('screens.decidir.noScore')) : t('screens.decidir.empty')],
    fazer: [t('screens.fazer.q'), next ? t('screens.fazer.a', { title: next.s.title, date: fmt(next.s.dueOn) }) : t('screens.fazer.empty')],
    medir: [t('screens.medir.q'), done.length ? t('screens.medir.a', { hits, done: t('n.goalsHit', { count: done.length }) }) : t('screens.medir.empty')],
    equipe: teamAnswer(),
    cronograma: [t('gantt.q'), view === 'cronograma' ? ganttAnswer(shown, project.gantt, ctx) : ''],
    bi: [t('screens.bi.q'), doing.length ? t('screens.bi.a', { late: lates.length ? t('n.lateSolutions', { count: lates.length }) : t('screens.bi.none'), doing: doing.length }) : t('screens.bi.empty')],
  }

  return (
    <ProjectContext.Provider value={ctx}>
      <AppShell projectId={settingsId} all={all} combined={combined} noIce={!anyIce} newLabel={project.flow === 'tasks' ? t('nav.newTask') : undefined} tab={view} shortcuts={shortcuts} onNewProblem={permission.canCreate ? () => setNewProblem('') : undefined}>
        <Head title={project.name} />
        <PageHeading question={screens[view][0]} answer={screens[view][1]} help={HELP[view]}>
          {/* Como no design: busca na linha do título, à direita, junto dos controles da tela. */}
          <div className="flex w-full flex-wrap items-center gap-2 lg:w-auto lg:flex-1 lg:justify-end">
            <div className="w-full min-w-0 sm:w-auto sm:flex-1 lg:max-w-[560px]">
              <FilterBar filters={filters} text={text} onChange={(f, x) => { setFilters(f); setText(x) }} />
            </div>
            <Button variant="outline" onClick={() => start()} aria-keyshortcuts="p">
              <ListChecks /> {t('queue.open')}
              {myPendings > 0 && <span className="rounded-full bg-brand-50 px-1.5 text-xs leading-5 font-medium text-brand-2 tabular-nums">{myPendings}</span>}
            </Button>
            {/* Ordem manual é por projeto: juntando projetos, só pela nota. */}
            {view === 'quadro' && layout === 'kanban' && !all && (
              <Segmented<Order> value={order} label={t('board.order')} options={[['score', ctx.ice ? t('board.byScore') : t('board.byDue')], ['manual', t('board.manual')]]} onChange={(v) => { setOrder(v); localStorage.setItem('rumo:order', v) }} />
            )}
            {view === 'quadro' && layout === 'kanban' && project.cards.some((c) => c.parentId) && (
              <div className="flex items-center gap-2">
                <Switch id="cards-filhos" checked={nested} onCheckedChange={(v) => { setNested(v); localStorage.setItem('rumo:nested', v ? '1' : '0') }} />
                <Label htmlFor="cards-filhos" className="text-sm whitespace-nowrap">{t('board.showChildren')}</Label>
              </div>
            )}
            {view === 'quadro' && (
              <Segmented value={layout} label={t('board.layout')} options={[['kanban', t('board.kanban')], ['lista', t('board.list')]]} onChange={(v) => { setLayout(v); localStorage.setItem('rumo:layout', v) }} />
            )}
            {/* Como em Configurações › Quadro: só quem administra o projeto. */}
            {view === 'quadro' && permission.admin && !all && <BoardEditorDialog projectId={project.id} board={project.board} stageColors={boardOptions.stageColors} allColumns={boardOptions.listColumns} ice={project.prioritization} via={layout === 'lista' ? 'list' : 'board'} />}
          </div>
        </PageHeading>
        {(filters.length > 0 || text) && !shown.length && <p role="status" className="mb-4 text-sm text-muted-foreground">{t('filter.none')}</p>}

        {view === 'quadro' && (layout === 'kanban' ? <Board cards={shown} canceled={canceled} order={all ? 'score' : order} nested={nested} /> : <ListView cards={shown} />)}
        {view === 'decidir' && <Decide cards={shown} />}
        {view === 'fazer' && <Execute cards={shown} />}
        {view === 'medir' && <Measure cards={shown} />}
        {view === 'equipe' && <Team cards={shown} />}
        {view === 'cronograma' && <Gantt cards={shown} />}
        {view === 'bi' && (
          <Bi
            cards={shown}
            filters={filters}
            onFilters={(f) => setFilters(f)}
            // Clicar numa linha do BI leva para a tela que mostra aquilo, já filtrada.
            onDrill={(f, to) => {
              sessionStorage.setItem(filterKey(key), JSON.stringify({ filters: f, text }))
              router.visit(VIEW_PATH(base, to))
            }}
          />
        )}

        <CardDrawer card={openCard} history={history} siblings={siblings} onClose={closeCard} />
        <QuickCard
          card={quick ? (project.cards.find((c) => c.id === quick.id) ?? null) : null}
          add={quick?.add}
          onClose={closeQuick}
          queue={queueItem && queue ? { pos: queue.i + 1, total: queue.items.length, item: queueItem, onNext: () => stepQueue(1), onPrev: () => stepQueue(-1), scope: queueScope, onScope: pickScope } : undefined}
        />
        <SkipDialog skip={skip} card={skip ? (project.cards.find((c) => c.id === skip.cardId) ?? null) : null} onClose={() => setSkip(null)} />
        <SolutionEditor card={editCard} solution={editSol} open={!!editing} onClose={() => setEditing(null)} />
        {permission.canCreate && <NewProblem open={newProblem !== null} initialTitle={newProblem ?? ''} originId={originId} projects={createIn} onClose={() => { setNewProblem(null); setOriginId(null) }} />}
        <CommandSearch onNewProblem={permission.canCreate ? (x) => setNewProblem(x) : undefined} />
      </AppShell>
    </ProjectContext.Provider>
  )
}
