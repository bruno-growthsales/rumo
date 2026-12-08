import { useEffect, useMemo, useState } from 'react'
import { Head, router, usePage } from '@inertiajs/react'
import { toast } from 'sonner'
import type { Card, CardHistory, Permission, Project, Solution, View } from '@/types'
import { AppShell, PageHeading } from '@/layouts/app-shell'
import { ProjectContext, makeStage, type Ctx } from '@/components/rumo/context'
import { FilterBar, type Filter } from '@/components/rumo/filter-bar'
import { CardDrawer } from '@/components/rumo/card-drawer'
import { SolutionEditor } from '@/components/rumo/solution-editor'
import { NewProblem } from '@/components/rumo/new-problem'
import { CommandSearch } from '@/components/rumo/command-search'
import { Board, type Order } from '@/components/rumo/views/board'
import { ListView } from '@/components/rumo/views/list'
import { Decide } from '@/components/rumo/views/decide'
import { Execute } from '@/components/rumo/views/execute'
import { Measure } from '@/components/rumo/views/measure'
import { Bi } from '@/components/rumo/views/bi'
import { Tabs, TabsList, TabsTrigger } from '@/components/ui/tabs'
import { api } from '@/lib/actions'
import { passCard } from '@/lib/filtering'
import { useI18n } from '@/lib/i18n'
import { byRank, doingSol, lateSol, solScore } from '@/lib/rumo'

type Props = {
  view: View
  permission: Permission
  project: Project
  openCardId: number | null
  history?: CardHistory
  today: string
}

const VIA: Record<View, string> = { quadro: 'board', decidir: 'decide', fazer: 'do', medir: 'measure', bi: 'bi' }
const stored = <T extends string>(key: string, fallback: T) => (localStorage.getItem(key) as T) || fallback

export default function ProjectShow({ view, permission, project, openCardId, history = { logs: [], comments: [] }, today }: Props) {
  const page = usePage()
  const i18n = useI18n()
  const { t, fmt } = i18n
  const meId = page.props.auth!.user.id
  const [layout, setLayout] = useState<'kanban' | 'lista'>(() => stored('rumo:layout', 'kanban'))
  const [order, setOrder] = useState<Order>(() => stored('rumo:order', 'score'))
  const [filters, setFilters] = useState<Filter[]>([])
  const [text, setText] = useState('')
  const [editing, setEditing] = useState<{ cardId: number; solutionId: number | null } | null>(null)
  const [newProblem, setNewProblem] = useState<string | null>(null)
  const mode = project.iceMode

  // Desfazer a última mudança de etapa.
  useEffect(() => {
    const moved = page.flash.moved
    if (!moved) return
    const stage = makeStage(i18n, project)
    toast(t('flashMoved', { stage: stage(moved.to) }), { action: { label: t('undo'), onClick: () => api.move(moved.cardId, moved.from, 'board') } })
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [page.flash])

  const ctx: Ctx = useMemo(() => {
    const url = (cardId: number | null) => {
      const u = new URL(window.location.href)
      if (cardId) u.searchParams.set('card', String(cardId))
      else u.searchParams.delete('card')
      return u.pathname + u.search
    }
    return {
      project,
      permission,
      today,
      meId,
      i18n,
      stage: makeStage(i18n, project),
      members: new Map(project.members.map((m) => [m.id, m])),
      areas: new Map(project.areas.map((a) => [a.id, a])),
      via: VIA[view],
      openCard: (id) => router.visit(url(id), { preserveState: true, preserveScroll: true, only: ['openCardId', 'history'] }),
      editSolution: (card: Card, sol?: Solution | null) => setEditing({ cardId: card.id, solutionId: sol?.id ?? null }),
    }
    // i18n muda junto com o idioma
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [project, permission, today, meId, view, i18n.locale])

  const lookup = { areaName: (id: number | null) => (id ? ctx.areas.get(id)?.name ?? '' : ''), memberName: (id: number) => ctx.members.get(id)?.name ?? '', mode, today }
  const live = project.cards.filter((c) => c.stage !== 5)
  const shown = live.filter((c) => passCard(c, filters, text, lookup))
  const canceled = project.cards.filter((c) => c.stage === 5)
  const openCard = project.cards.find((c) => c.id === openCardId) ?? null
  const siblings = openCard ? shown.filter((c) => c.stage === openCard.stage) : []
  const editCard = editing ? project.cards.find((c) => c.id === editing.cardId) ?? null : null
  const editSol = editCard && editing?.solutionId ? editCard.solutions.find((s) => s.id === editing.solutionId) ?? null : null
  const closeCard = () => router.visit(window.location.pathname, { preserveState: true, preserveScroll: true, only: ['openCardId'] })

  const doing = live.flatMap((c) => c.solutions.filter((s) => doingSol(c, s)).map((s) => ({ c, s })))
  const ideas = live.filter((c) => c.stage < 3).flatMap((c) => c.solutions.filter((s) => !s.inUse && !s.done)).sort(byRank(mode))
  const next = doing.filter((x) => x.s.effectiveDue).sort((a, b) => a.s.effectiveDue!.localeCompare(b.s.effectiveDue!))[0]
  const lates = doing.filter((x) => lateSol(x.c, x.s, today))
  const done = live.filter((c) => c.stage === 4)
  const hits = done.filter((c) => c.hit === 'hit').length
  const open = live.filter((c) => c.stage < 4)
  const screens: Record<View, [string, string]> = {
    quadro: [t('screens.quadro.q'), open.length ? t('screens.quadro.a', { open: t('n.openProblems', { count: open.length }), doing: t('n.solutions', { count: doing.length }) }) : t('screens.quadro.empty')],
    decidir: [t('screens.decidir.q'), ideas.length ? (solScore(ideas[0], mode) ? t('screens.decidir.a', { title: ideas[0].title }) : t('screens.decidir.noScore')) : t('screens.decidir.empty')],
    fazer: [t('screens.fazer.q'), next ? t('screens.fazer.a', { title: next.s.title, date: fmt(next.s.effectiveDue) }) : t('screens.fazer.empty')],
    medir: [t('screens.medir.q'), done.length ? t('screens.medir.a', { hits, done: t('n.goalsHit', { count: done.length }) }) : t('screens.medir.empty')],
    bi: [t('screens.bi.q'), doing.length ? t('screens.bi.a', { late: lates.length ? t('n.lateSolutions', { count: lates.length }) : t('screens.bi.none'), doing: doing.length }) : t('screens.bi.empty')],
  }

  return (
    <ProjectContext.Provider value={ctx}>
      <AppShell projectId={project.id} tab={view} onNewProblem={permission.canCreate ? () => setNewProblem('') : undefined}>
        <Head title={project.name} />
        <PageHeading question={screens[view][0]} answer={screens[view][1]}>
          {view === 'quadro' && (
            <div className="flex flex-wrap items-center gap-2">
              {layout === 'kanban' && (
                <Tabs value={order} onValueChange={(v) => { setOrder(v as Order); localStorage.setItem('rumo:order', v) }}>
                  <TabsList aria-label={t('board.order')}>
                    <TabsTrigger value="score">{t('board.byScore')}</TabsTrigger>
                    <TabsTrigger value="manual">{t('board.manual')}</TabsTrigger>
                  </TabsList>
                </Tabs>
              )}
              <Tabs value={layout} onValueChange={(v) => { setLayout(v as 'kanban' | 'lista'); localStorage.setItem('rumo:layout', v) }}>
                <TabsList>
                  <TabsTrigger value="kanban">{t('board.kanban')}</TabsTrigger>
                  <TabsTrigger value="lista">{t('board.list')}</TabsTrigger>
                </TabsList>
              </Tabs>
            </div>
          )}
        </PageHeading>

        {(view === 'quadro' || view === 'fazer' || view === 'decidir') && (
          <div className="mb-4">
            <FilterBar filters={filters} text={text} onChange={(f, x) => { setFilters(f); setText(x) }} />
            {(filters.length > 0 || text) && !shown.length && <p role="status" className="mt-3 text-sm text-muted-foreground">{t('filter.none')}</p>}
          </div>
        )}

        {view === 'quadro' && (layout === 'kanban' ? <Board cards={shown} canceled={canceled} order={order} /> : <ListView cards={shown} />)}
        {view === 'decidir' && <Decide cards={shown} />}
        {view === 'fazer' && <Execute cards={shown} />}
        {view === 'medir' && <Measure cards={live} />}
        {view === 'bi' && <Bi cards={live} />}

        <CardDrawer card={openCard} history={history} siblings={siblings} onClose={closeCard} />
        <SolutionEditor card={editCard} solution={editSol} open={!!editing} onClose={() => setEditing(null)} />
        {permission.canCreate && <NewProblem open={newProblem !== null} initialTitle={newProblem ?? ''} onClose={() => setNewProblem(null)} />}
        <CommandSearch onNewProblem={permission.canCreate ? (x) => setNewProblem(x) : undefined} />
      </AppShell>
    </ProjectContext.Provider>
  )
}
