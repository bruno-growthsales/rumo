import { useEffect, useMemo, useState } from 'react'
import { Head, router, usePage } from '@inertiajs/react'
import { toast } from 'sonner'
import type { Card, Criteria, LogEntry, Permission, Project, Solution, View } from '@/types'
import { AppShell, PageHeading } from '@/layouts/app-shell'
import { ProjectContext, type Ctx } from '@/components/rumo/context'
import { FilterBar, type Filter } from '@/components/rumo/filter-bar'
import { CardDrawer } from '@/components/rumo/card-drawer'
import { SolutionEditor } from '@/components/rumo/solution-editor'
import { NewProblem } from '@/components/rumo/new-problem'
import { CommandSearch } from '@/components/rumo/command-search'
import { Board } from '@/components/rumo/views/board'
import { ListView } from '@/components/rumo/views/list'
import { Decide } from '@/components/rumo/views/decide'
import { Execute } from '@/components/rumo/views/execute'
import { Measure } from '@/components/rumo/views/measure'
import { Bi } from '@/components/rumo/views/bi'
import { Tabs, TabsList, TabsTrigger } from '@/components/ui/tabs'
import { api } from '@/lib/actions'
import { passCard } from '@/lib/filtering'
import { byRank, doingSol, fmt, lateSol, plural, solScore } from '@/lib/rumo'

type Props = {
  view: View
  permission: Permission
  project: Project
  openCardId: number | null
  history?: LogEntry[]
  criteria: Criteria
  stageNames: string[]
  stageColors: string[]
  today: string
}

const VIA: Record<View, string> = { quadro: 'Quadro', decidir: 'Decidir', fazer: 'Fazer', medir: 'Medir', bi: 'BI' }

export default function ProjectShow({ view, permission, project, openCardId, history = [], criteria, stageNames, today }: Props) {
  const page = usePage()
  const meId = page.props.auth!.user.id
  const [layout, setLayout] = useState<'kanban' | 'lista'>(() => (localStorage.getItem('rumo:layout') as 'kanban' | 'lista') || 'kanban')
  const [filters, setFilters] = useState<Filter[]>([])
  const [text, setText] = useState('')
  const [editing, setEditing] = useState<{ cardId: number; solutionId: number | null } | null>(null)
  const [newProblem, setNewProblem] = useState<string | null>(null)
  const mode = project.iceMode

  // Desfazer a última mudança de etapa.
  useEffect(() => {
    const moved = page.flash.moved
    if (!moved) return
    toast(`Movido pra ${stageNames[moved.to]}`, { action: { label: 'Desfazer', onClick: () => api.move(moved.cardId, moved.from, 'Quadro') } })
  }, [page.flash, stageNames])

  const ctx: Ctx = useMemo(() => {
    const members = new Map(project.members.map((m) => [m.id, m]))
    const areas = new Map(project.areas.map((a) => [a.id, a]))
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
      members,
      areas,
      criteria,
      stageNames,
      via: VIA[view],
      openCard: (id) => router.visit(url(id), { preserveState: true, preserveScroll: true, only: ['openCardId', 'history'] }),
      editSolution: (card: Card, sol?: Solution | null) => setEditing({ cardId: card.id, solutionId: sol?.id ?? null }),
    }
  }, [project, permission, today, meId, criteria, stageNames, view])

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
  const hits = done.filter((c) => c.hit === 'Atingiu').length
  const open = live.filter((c) => c.stage < 4)
  const screens: Record<View, [string, string]> = {
    quadro: ['Qual problema estamos resolvendo?', open.length ? `${plural(open.length, 'problema aberto', 'problemas abertos')}, ${plural(doing.length, 'solução', 'soluções')} em uso.` : 'Nenhum problema aberto. Comece em Novo problema.'],
    decidir: ['Qual ideia vem primeiro?', ideas.length ? (solScore(ideas[0], mode) ? `${ideas[0].title}.` : 'Dê as notas com o time pra descobrir.') : 'Nenhuma ideia na fila.'],
    fazer: ['Quem faz o quê, e até quando?', next ? `Primeira entrega: ${next.s.title}, ${fmt(next.s.effectiveDue)}.` : 'Nada com data marcada.'],
    medir: ['Deu certo?', done.length ? `${hits} de ${plural(done.length, 'meta atingida', 'metas atingidas')}.` : 'Nenhum card finalizado ainda.'],
    bi: ['Como estamos?', doing.length ? `${lates.length ? plural(lates.length, 'solução atrasada', 'soluções atrasadas') : 'Nada atrasado'}, ${doing.length} em uso.` : 'Nenhuma solução em uso.'],
  }

  return (
    <ProjectContext.Provider value={ctx}>
      <AppShell projectId={project.id} tab={view} onNewProblem={permission.canCreate ? () => setNewProblem('') : undefined}>
        <Head title={project.name} />
        <PageHeading question={screens[view][0]} answer={screens[view][1]}>
          {view === 'quadro' && (
            <Tabs
              value={layout}
              onValueChange={(v) => {
                setLayout(v as 'kanban' | 'lista')
                localStorage.setItem('rumo:layout', v)
              }}
            >
              <TabsList>
                <TabsTrigger value="kanban">Kanban</TabsTrigger>
                <TabsTrigger value="lista">Lista</TabsTrigger>
              </TabsList>
            </Tabs>
          )}
        </PageHeading>

        {(view === 'quadro' || view === 'fazer' || view === 'decidir') && (
          <div className="mb-4">
            <FilterBar filters={filters} text={text} onChange={(f, t) => { setFilters(f); setText(t) }} />
            {(filters.length > 0 || text) && !shown.length && <p role="status" className="mt-3 text-sm text-muted-foreground">Nada com esse filtro.</p>}
          </div>
        )}

        {view === 'quadro' && (layout === 'kanban' ? <Board cards={shown} canceled={canceled} /> : <ListView cards={shown} />)}
        {view === 'decidir' && <Decide cards={shown} />}
        {view === 'fazer' && <Execute cards={shown} />}
        {view === 'medir' && <Measure cards={live} />}
        {view === 'bi' && <Bi cards={live} />}

        <CardDrawer card={openCard} history={history} siblings={siblings} onClose={closeCard} />
        <SolutionEditor card={editCard} solution={editSol} open={!!editing} onClose={() => setEditing(null)} />
        {permission.canCreate && <NewProblem open={newProblem !== null} initialTitle={newProblem ?? ''} onClose={() => setNewProblem(null)} />}
        <CommandSearch onNewProblem={permission.canCreate ? (t) => setNewProblem(t) : undefined} />
      </AppShell>
    </ProjectContext.Provider>
  )
}
