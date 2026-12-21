import { useState } from 'react'
import { router } from '@inertiajs/react'
import { ArrowUpRight, ChevronDown } from 'lucide-react'
import type { Card, Sub } from '@/types'
import { api } from '@/lib/actions'
import { ancestorsOf, childrenOf, day, decide, doingSub, dueOf, involves, lateSub, nota, openSubs, pc, rankOf, subScore } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Checkbox } from '@/components/ui/checkbox'
import { Switch } from '@/components/ui/switch'
import { Label } from '@/components/ui/label'
import { Segmented } from '../segmented'
import { Empty } from '../bits'
import { Faces } from '../person'
import { peopleOf, useProject } from '../context'
import { RunningTimer, TimerButton, useTimer } from '../time'
import { BlockedBadge } from '../links'

// Item do Fazer: uma subtarefa em andamento (s) do card de cima (c).
type Item = { c: Card; s: Sub }
type Order = 'prioridade' | 'prazo' | 'hoje'
// Parte da agenda: uma subtarefa de dentro (st), ou a própria subtarefa quando ela não tem filhas.
type Part = Item & { st: Card | null; due: string | null; who: number[] }
// Linha da agenda de Hoje: parte de uma subtarefa ou uma tarefa solta (modo tarefas), com a nota
// (de 0 a 1, para juntar métodos) e o card do cronômetro.
type Day = { key: string; part?: Part; task?: Card; clock?: Card; due: string | null; rank: number; timed: Card | null }

// Quem faz o quê, e até quando.
export function Execute({ cards }: { cards: Card[] }) {
  const ctx = useProject()
  const { t, fmt, range, locale } = ctx.i18n
  // Sem escolha, abre em Hoje quando há algo do dia; senão na ordem de sempre.
  const [picked, setOrder] = useState<Order | null>(null)
  const timer = useTimer()
  const [mine, setMine] = useState(false)
  const [open, setOpen] = useState<Record<number, boolean>>({})
  const [showPlanned, setShowPlanned] = useState(false)
  // Nota na priorização do projeto de cada card ("Todos os projetos" junta métodos diferentes).
  const prioOf = ctx.prioOf
  const today = ctx.today
  // Subtarefas em andamento. A que já aparece como item mostra as filhas dentro dela
  // (não viram itens à parte).
  const candidates: Item[] = cards.flatMap((c) => c.subtasks.filter((s) => doingSub(c, s)).map((s) => ({ c, s })))
  const shownIds = new Set(candidates.map(({ s }) => s.id))
  const all = candidates.filter(({ c }) => !shownIds.has(c.id))
  const filtered = all.filter(({ s }) => !mine || involves(s, ctx.meId))
  const rank = (a: Item, b: Item) => rankOf(subScore(b.s, prioOf(b.c)), prioOf(b.c)) - rankOf(subScore(a.s, prioOf(a.c)), prioOf(a.c)) || (a.s.dueOn || '9999').localeCompare(b.s.dueOn || '9999')
  const byDue = (a: Item, b: Item) => (a.s.dueOn || '9999').localeCompare(b.s.dueOn || '9999')
  // O card da subtarefa e as filhas dela (não canceladas).
  const cardOf = (s: Sub) => ctx.project.cards.find((x) => x.id === s.id)
  const inner = (s: Sub) => childrenOf(ctx.project.cards, s.id).filter((x) => x.stage !== 5)
  const sorted = [...filtered].sort(picked === 'prazo' || (!picked && !ctx.ice) ? byDue : rank)
  // Tarefas (modo tarefas) estão em andamento em qualquer etapa antes de Finalizado.
  const running = sorted.filter(({ c }) => (c.task ? c.stage < 4 : c.stage === 2))
  const planned = sorted.filter(({ c }) => !c.task && c.stage === 1)
  // Caminho do card na árvore ("Pai › Filho"), para saber de onde vem cada coisa.
  const parentPath = (c: Card) => ancestorsOf(ctx.project.cards, c).reverse().map((x) => x.title).join(' › ')
  // Caminho até o card, com o título dele clicável para abrir o card.
  const cardPath = (c: Card) => {
    const parents = parentPath(c)
    return (
      <span className="block truncate text-sm text-muted-foreground">
        {parents && `${parents} › `}
        <button type="button" onClick={() => ctx.openCard(c.id)} className="text-left hover:text-ink hover:underline">
          {c.title}
        </button>
        {ctx.all && ` · ${ctx.scopeOf(c).name}`}
      </span>
    )
  }
  // Tarefas sem subtarefa em aberto: a própria tarefa é o que fazer (responsável e prazo
  // do card). Com subtarefas abertas, quem aparece são elas.
  const loose = cards
    .filter((c) => c.task && c.stage < 4 && !openSubs(c).length && !shownIds.has(c.id) && (!mine || c.ownerId === ctx.meId))
    .sort((a, b) => (dueOf(a) ?? '9999').localeCompare(dueOf(b) ?? '9999'))
  // Tarefa solta do dia: vence até hoje ou já está em execução.
  const looseToday = loose.filter((c) => (!!c.dueDate && c.dueDate <= today) || c.stage === 2)
  const weak = filtered.filter(({ c, s }) => ctx.scoreOf(c) !== null && !!s.idea && decide(s.idea, prioOf(c)) !== 'start')

  // Hoje: o que já começou e não terminou, o que venceu e o que tem cronômetro ligado.
  // Atrasados primeiro; depois a nota no método do projeto; depois o prazo.
  const agenda: Part[] = running
    .flatMap(({ c, s }): Part[] => {
      const list = inner(s)
      const own = s.ownerId ? [s.ownerId] : []
      return list.length ? list.map((st) => ({ c, s, st, due: st.dueOn || s.dueOn, who: st.ownerId ? [st.ownerId] : own })) : [{ c, s, st: null, due: s.dueOn, who: own }]
    })
    .filter((p) => !(p.st ? p.st.stage === 4 : p.s.done))
  const cardIdOf = (p: Part) => p.st?.id ?? p.s.id
  const started = (p: Part) => (p.st?.startsOn || p.s.startsOn || '') <= today || (!!p.due && p.due <= today) || timer?.cardId === cardIdOf(p)
  const rankOfCard = (c: Card) => rankOf(ctx.scoreOf(c) ?? 0, prioOf(c))
  const partRank = (p: Part) => (p.s.idea && ctx.scoreOf(p.c) !== null ? rankOf(subScore(p.s, prioOf(p.c)), prioOf(p.c)) : rankOfCard(p.c))
  const late = (d: Day) => !!d.due && d.due < today
  const days: Day[] = [
    ...agenda.filter(started).map((p) => ({ key: `p${p.s.id}-${p.st?.id ?? 'self'}`, part: p, due: p.due, rank: partRank(p), timed: p.st ?? cardOf(p.s) ?? null })),
    ...loose.filter((c) => looseToday.includes(c) || timer?.cardId === c.id).map((c) => ({ key: `t${c.id}`, task: c, due: c.dueDate, rank: rankOfCard(c), timed: c })),
  ]
  // Cronômetro ligado num card que não entrou acima (o próprio problema, um card em Planejamento).
  const clocked = timer && !days.some((d) => d.timed?.id === timer.cardId) ? cards.find((c) => c.id === timer.cardId && c.stage < 4) : undefined
  if (clocked) days.push({ key: `c${clocked.id}`, clock: clocked, due: clocked.dueDate, rank: rankOfCard(clocked), timed: clocked })
  days.sort((a, b) => Number(late(b)) - Number(late(a)) || b.rank - a.rank || (a.due || '9999').localeCompare(b.due || '9999'))
  const order: Order = picked ?? (days.length ? 'hoje' : ctx.ice ? 'prioridade' : 'prazo')

  // Régua de semanas para os passos (mesma conta do protótipo).
  const spans: [number, number][] = []
  filtered.forEach(({ s }) =>
    (inner(s).length ? inner(s) : [null]).forEach((st) => {
      const b = st?.dueOn || s.dueOn
      const a = st?.startsOn || st?.dueOn || s.startsOn
      if (a && b) spans.push([day(a), day(b)])
    }),
  )
  const now = day(today)
  let d0 = Math.min(now, ...spans.map((x) => x[0]))
  d0 -= (d0 + 3) % 7
  const weeks = Math.max(4, Math.ceil((Math.max(now, ...spans.map((x) => x[1])) + 1 - d0) / 7))
  const len = weeks * 7
  const todayX = pc(((now + 0.5 - d0) / len) * 100)

  const status = (c: Card, s: Sub) => {
    const late = lateSub(c, s, today)
    const text = s.dueOn ? t(late ? 'execute.lateSince' : 'execute.until', { date: fmt(s.dueOn) }) : t('execute.noDue')
    return { text, hot: late || !s.dueOn || !s.ownerId }
  }

  // Concluir a tarefa leva o card para Finalizado (precisa poder mover).
  const TaskRow = ({ c }: { c: Card }) => {
    const late = !!c.dueDate && c.dueDate < today
    const txt = !c.dueDate ? t('execute.noDue') : late ? t('execute.lateSince', { date: fmt(c.dueDate) }) : t('execute.until', { date: fmt(c.dueDate) })
    const id = `task-${c.id}`
    return (
      <section className="border-b">
        <div className="grid grid-cols-[3rem_minmax(0,1fr)_auto] items-center gap-x-4 gap-y-1 py-4 sm:grid-cols-[3rem_minmax(0,1fr)_2.5rem_3rem_minmax(9rem,auto)_2rem]">
          <span className="col-start-1 row-start-1 flex justify-center sm:col-auto sm:row-auto">
            <Checkbox id={id} disabled={!c.canMove} onCheckedChange={() => api.move(c.id, 4, 'do')} aria-label={t('execute.finishTask', { title: c.title })} />
          </span>
          <button type="button" onClick={() => ctx.openCard(c.id)} className="col-start-2 row-start-1 min-w-0 text-left sm:col-auto sm:row-auto">
            <span className="block truncate text-[15px] font-medium">{c.title}</span>
            <span className="block truncate text-sm text-muted-foreground">{[ctx.stage(c.stage), parentPath(c) || null, ctx.all ? ctx.scopeOf(c).name : null].filter(Boolean).join(' · ')}</span>
          </button>
          <span className="hidden sm:block"><Faces people={peopleOf(ctx, c.ownerId ? [c.ownerId] : [])} need size="md" /></span>
          <span className="hidden sm:block" />
          <span className={cn('col-start-2 row-start-2 text-sm sm:col-auto sm:row-auto', late || !c.dueDate || !c.ownerId ? 'text-danger-2' : 'text-ink-3')}>
            {txt}
            <BlockedBadge card={c} className="ml-2" />
          </span>
          <span className="col-start-3 row-start-1 sm:col-auto sm:row-auto"><TimerButton card={c} /></span>
        </div>
      </section>
    )
  }

  const Row = ({ c, s }: Item) => {
    const shown = open[s.id] ?? false
    const kid = cardOf(s)
    const list = inner(s)
    const done = list.filter((x) => x.stage === 4).length
    const st = status(c, s)
    const parts: (Card | null)[] = list.length ? list : [null]
    const canCheck = c.canEdit || !!kid?.canEdit
    return (
      <section className={cn('border-b', s.blocked && 'bg-danger-50/40')}>
        <div className="grid grid-cols-[3rem_minmax(0,1fr)_auto] items-center gap-x-4 gap-y-1 py-4 sm:grid-cols-[3rem_minmax(0,1fr)_2.5rem_3rem_minmax(9rem,auto)_2rem]">
          <span className="col-start-1 row-start-1 font-editorial text-2xl leading-none text-ink-3 tabular-nums sm:col-auto sm:row-auto">{ctx.scoreOf(c) !== null && s.idea ? nota(subScore(s, prioOf(c)), prioOf(c), locale) : ''}</span>
          {/* Nome da subtarefa abre a subtarefa; título do card abre o card. */}
          <div className="col-start-2 row-start-1 min-w-0 sm:col-auto sm:row-auto">
            <button type="button" onClick={() => ctx.openCard(s.id)} className="block max-w-full truncate text-left text-[15px] font-medium hover:underline">
              {s.title}
            </button>
            {cardPath(c)}
          </div>
          <span className="hidden sm:block"><Faces people={peopleOf(ctx, s.ownerId ? [s.ownerId] : [])} need size="md" /></span>
          <span className="hidden text-sm text-ink-3 tabular-nums sm:block">{list.length ? `${done}/${list.length}` : ''}</span>
          <span className={cn('col-start-2 row-start-2 text-sm sm:col-auto sm:row-auto', st.hot ? 'text-danger-2' : 'text-ink-3')}>
            {st.text}
            {kid && <BlockedBadge card={kid} className="ml-2" />}
          </span>
          <button
            type="button"
            className="col-start-3 row-start-1 inline-flex size-8 items-center justify-center rounded-md hover:bg-paper-2 sm:col-start-6 sm:row-auto"
            onClick={() => setOpen({ ...open, [s.id]: !shown })}
            aria-expanded={shown}
            aria-label={shown ? t('execute.hideSteps') : t('execute.seeSteps')}
          >
            <ChevronDown className={cn('size-4 transition-transform', shown && 'rotate-180')} />
          </button>
        </div>
        {shown && (
          <div className="pb-4 sm:pl-16">
            {parts.map((stp) => {
              const b = stp?.dueOn || s.dueOn
              const a = stp?.startsOn || (stp?.dueOn ? stp.dueOn : s.startsOn)
              const ok = a && b && b >= a
              const isDone = stp ? stp.stage === 4 : s.done
              const late = !isDone && !!b && b < today
              const id = `st-${s.id}-${stp?.id ?? 'self'}`
              return (
                <div key={id} className="grid min-h-11 grid-cols-[1.25rem_minmax(0,1fr)_auto] items-center gap-3 md:grid-cols-[1.25rem_minmax(0,1fr)_2rem_7.5rem_minmax(0,1.2fr)]">
                  <Checkbox id={id} checked={isDone} disabled={!canCheck || c.stage > 3} onCheckedChange={() => api.check(stp ? stp.id : s.id, !isDone, 'do')} />
                  <label htmlFor={id} className={cn('truncate text-sm', isDone && 'text-muted-foreground line-through decoration-muted-2')}>
                    {stp ? stp.title : t('execute.solutionDone')}
                  </label>
                  <span className="hidden md:block"><Faces people={peopleOf(ctx, stp?.ownerId ? [stp.ownerId] : s.ownerId ? [s.ownerId] : [])} /></span>
                  <span className={cn('text-sm whitespace-nowrap', late ? 'text-danger-2' : 'text-muted-foreground')}>{ok ? range(a, b) : t('execute.noDate')}</span>
                  {/* Mini Gantt: barra da subtarefa e a linha de hoje. */}
                  <span className="relative hidden h-4 md:block" aria-hidden="true">
                    {ok && (
                      <span
                        className={cn('absolute top-1/2 h-1.5 -translate-y-1/2 rounded-full', isDone ? 'bg-muted-2' : late ? 'bg-danger' : 'bg-ink')}
                        style={{ left: pc(((day(a!) - d0) / len) * 100), width: `max(6px, ${pc(((day(b!) - day(a!) + 1) / len) * 100)})` }}
                      />
                    )}
                    <span className="absolute inset-y-0 w-0.5 bg-danger" style={{ left: todayX }} />
                  </span>
                </div>
              )
            })}
            <div className="flex flex-wrap items-center gap-2 pt-3">
              <Button variant="outline" size="sm" onClick={() => ctx.openCard(s.id)}>
                {t('card.kids.openCard')} <ArrowUpRight />
              </Button>
              {kid && <TimerButton card={kid} />}
            </div>
          </div>
        )}
      </section>
    )
  }

  const empty = !running.length && !planned.length && !loose.length
  // Por prazo, tarefas e subtarefas se intercalam; por prioridade, as tarefas vêm depois (sem nota).
  const mixed: { c: Card; s?: Sub; due: string }[] = [
    ...running.map(({ c, s }) => ({ c, s, due: s.dueOn ?? '9999' })),
    ...loose.map((c) => ({ c, due: c.dueDate ?? '9999' })),
  ]
  if (order === 'prazo') mixed.sort((a, b) => a.due.localeCompare(b.due))

  return (
    <div className="space-y-4">
      <div className="flex flex-wrap items-center gap-x-6 gap-y-3">
        <Segmented<Order>
          value={order}
          label={t('board.order')}
          options={[...(ctx.ice ? [['prioridade', t('execute.priority')] as [Order, string]] : []), ['prazo', t('execute.due')], ['hoje', `${t('execute.today')} ${days.length}`]]}
          onChange={setOrder}
        />
        <RunningTimer />
        <div className="flex items-center gap-2">
          <Switch id="so-minhas" checked={mine} onCheckedChange={setMine} />
          <Label htmlFor="so-minhas">{t('execute.mine')}</Label>
        </div>
        {weak.length > 0 && order !== 'hoje' && (
          <button type="button" className="ml-auto text-sm text-danger-2 hover:underline" onClick={() => router.visit(`${ctx.base}/decidir`)}>
            {t('n.weak', { count: weak.length })}
          </button>
        )}
      </div>

      {order === 'hoje' ? (
        <>
          <p className="text-sm text-muted-foreground">{days.length ? t('execute.agendaNote') : t('execute.nothingToday')}</p>
          <ul className="border-t" aria-label={t('execute.today')}>
            {days.map((d) => {
              if (d.task) return <li key={d.key}><TaskRow c={d.task} /></li>
              if (d.clock)
                return (
                  <li key={d.key} className="grid grid-cols-[1.25rem_minmax(0,1fr)_auto] items-center gap-x-4 border-b py-3 sm:grid-cols-[1.25rem_2.5rem_minmax(0,1fr)_auto]">
                    <span />
                    <span className="hidden sm:block" />
                    <div className="min-w-0">
                      <button type="button" onClick={() => ctx.openCard(d.clock!.id)} className="block max-w-full truncate text-left text-[15px] hover:underline">{d.clock.title}</button>
                      <span className="block truncate text-sm text-muted-foreground">{[ctx.stage(d.clock.stage), parentPath(d.clock) || null].filter(Boolean).join(' · ')}</span>
                    </div>
                    <TimerButton card={d.clock} />
                  </li>
                )
              const p = d.part!
              const isLate = late(d)
              const txt = p.s.blocked ? t('sol.blocked') : !p.due ? t('execute.noDue') : isLate ? t('execute.lateSince', { date: fmt(p.due) }) : p.due === today ? t('execute.dueToday') : t('execute.until', { date: fmt(p.due) })
              const hot = p.s.blocked || !p.due || p.due <= today
              const id = `ag-${p.s.id}-${p.st?.id ?? 'self'}`
              const title = p.st ? p.st.title : p.s.title
              const n = ctx.scoreOf(p.c) !== null && p.s.idea ? nota(subScore(p.s, prioOf(p.c)), prioOf(p.c), locale) : ''
              return (
                <li key={d.key} className="grid grid-cols-[1.25rem_minmax(0,1fr)_auto] items-center gap-x-4 gap-y-1 border-b py-3 sm:grid-cols-[1.25rem_2.5rem_minmax(0,1fr)_2rem_minmax(9rem,auto)_auto]">
                  <Checkbox id={id} disabled={!(p.c.canEdit || !!d.timed?.canEdit)} onCheckedChange={() => api.check(cardIdOf(p), true, 'do')} aria-label={t('execute.finishTask', { title })} />
                  <span className="hidden font-editorial text-xl leading-none text-ink-3 tabular-nums sm:block">{n}</span>
                  <div className="min-w-0">
                    <button type="button" onClick={() => ctx.openCard(cardIdOf(p))} className="block max-w-full truncate text-left text-[15px] hover:underline">{title}</button>
                    <span className="block truncate text-sm text-muted-foreground">
                      {p.st && (
                        <>
                          <button type="button" onClick={() => ctx.openCard(p.s.id)} className="text-left hover:text-ink hover:underline">{p.s.title}</button>
                          {' · '}
                        </>
                      )}
                      <button type="button" onClick={() => ctx.openCard(p.c.id)} className="text-left hover:text-ink hover:underline">{p.c.title}</button>
                      {ctx.all && ` · ${ctx.scopeOf(p.c).name}`}
                    </span>
                  </div>
                  <span className="hidden sm:block"><Faces people={peopleOf(ctx, p.who)} need /></span>
                  <span className={cn('col-start-2 text-sm sm:col-start-auto', hot ? 'text-danger-2' : 'text-muted-foreground')}>{txt}</span>
                  <span className="col-start-3 row-start-1 sm:col-start-auto sm:row-start-auto">{d.timed && <TimerButton card={d.timed} />}</span>
                </li>
              )
            })}
          </ul>
        </>
      ) : (
        <>
          {empty && <Empty>{mine ? t('execute.emptyMine') : t('execute.empty')}</Empty>}
          {(running.length > 0 || loose.length > 0) && (
            <div className="border-t">
              {mixed.map((x) => (x.c && x.s ? <Row key={`s${x.s.id}`} c={x.c} s={x.s} /> : <TaskRow key={`t${x.c.id}`} c={x.c} />))}
            </div>
          )}
          {planned.length > 0 && (
            <div>
              <Button variant="ghost" size="sm" onClick={() => setShowPlanned(!showPlanned)} aria-expanded={showPlanned}>
                <ChevronDown className={cn('transition-transform', showPlanned && 'rotate-180')} /> {t('n.inPlanning', { count: planned.length })}
              </Button>
              {showPlanned && <div className="mt-2 border-t">{planned.map((x) => <Row key={x.s.id} {...x} />)}</div>}
            </div>
          )}
          <p className="text-xs text-muted-foreground">{t('execute.note', { date: fmt(today) })}</p>
        </>
      )}
    </div>
  )
}
