import { useState } from 'react'
import { ChevronDown, ChevronRight, Lock, LockOpen } from 'lucide-react'
import type { Card, Solution } from '@/types'
import { api } from '@/lib/actions'
import { byRank, doingSol, involves, lateSol } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Checkbox } from '@/components/ui/checkbox'
import { Switch } from '@/components/ui/switch'
import { Label } from '@/components/ui/label'
import { Tabs, TabsList, TabsTrigger } from '@/components/ui/tabs'
import { Bar, DateRange, Empty } from '../bits'
import { Faces } from '../person'
import { peopleOf, useProject } from '../context'

type Item = { c: Card; s: Solution }

// Quem faz o quê, e até quando.
export function Execute({ cards }: { cards: Card[] }) {
  const ctx = useProject()
  const { t, fmt, range } = ctx.i18n
  const [order, setOrder] = useState<'nota' | 'prazo'>('prazo')
  const [mine, setMine] = useState(false)
  const [open, setOpen] = useState<Record<number, boolean>>({})
  const mode = ctx.project.iceMode
  const all: Item[] = cards.flatMap((c) => c.solutions.filter((s) => doingSol(c, s)).map((s) => ({ c, s })))
  const filtered = all.filter(({ s }) => !mine || involves(s, ctx.meId))
  const sorter = order === 'prazo' ? (a: Item, b: Item) => (a.s.effectiveDue || '9999').localeCompare(b.s.effectiveDue || '9999') : (a: Item, b: Item) => byRank(mode)(a.s, b.s)
  const running = filtered.filter(({ c }) => c.stage === 2).sort(sorter)
  const planned = filtered.filter(({ c }) => c.stage === 1).sort(sorter)

  const Group = ({ c, s }: Item) => {
    const shown = open[s.id] ?? s.steps.length > 0
    const late = lateSol(c, s, ctx.today)
    const done = s.steps.filter((x) => x.done).length
    return (
      <section className={cn('rounded-xl border bg-paper-3', s.blocked && 'border-danger-100')}>
        <div className="flex flex-wrap items-center gap-3 px-3 py-3 sm:px-4">
          <button type="button" className="inline-flex size-7 items-center justify-center rounded-md hover:bg-paper-2" onClick={() => setOpen({ ...open, [s.id]: !shown })} aria-expanded={shown} aria-label={shown ? t('execute.hideSteps') : t('execute.seeSteps')}>
            {shown ? <ChevronDown className="size-4" /> : <ChevronRight className="size-4" />}
          </button>
          <button type="button" onClick={() => ctx.editSolution(c, s)} className="min-w-0 flex-1 text-left">
            <span className="block truncate text-sm font-medium">{s.title}</span>
            <span className="block truncate text-xs text-muted-foreground">{c.title}</span>
          </button>
          <Faces people={peopleOf(ctx, s.assigneeIds)} need />
          {s.steps.length > 0 && <span className="flex items-center gap-2 text-xs text-muted-foreground"><Bar value={done} total={s.steps.length} late={late} /> {done}/{s.steps.length}</span>}
          <DateRange start={s.effectiveStart} end={s.effectiveDue} late={late} need />
          {s.blocked && <span className="rounded-full bg-danger-100 px-2 py-0.5 text-xs text-danger-2">{t('sol.blocked')}</span>}
        </div>
        {shown && (
          <div className="border-t px-3 py-2 sm:px-4">
            {s.steps.length === 0 && <p className="py-2 pl-10 text-xs text-muted-foreground">{t('execute.noSteps')} {s.readyCriteria ? t('execute.readyWhen', { text: s.readyCriteria }) : ''}</p>}
            {s.steps.map((st) => (
              <div key={st.id} className="flex min-h-11 items-center gap-3 pl-2">
                <Checkbox id={`st-${st.id}`} checked={st.done} disabled={!c.canEdit} onCheckedChange={() => api.toggleStep(s.id, st.id, 'do')} />
                <label htmlFor={`st-${st.id}`} className={cn('flex-1 text-sm', st.done && 'text-muted-foreground line-through decoration-muted-2')}>
                  {st.title}
                </label>
                <Faces people={peopleOf(ctx, st.assigneeIds)} />
                <span className={cn('w-24 text-right text-xs', !st.done && st.dueOn && st.dueOn < ctx.today ? 'text-danger-2' : 'text-muted-foreground')}>{range(st.startsOn, st.dueOn)}</span>
              </div>
            ))}
            {c.canEdit && (
              <div className="flex flex-wrap gap-2 py-2 pl-10">
                <Button variant="outline" size="sm" onClick={() => ctx.editSolution(c, s)}>
                  {t('common.edit')}
                </Button>
                <Button variant="outline" size="sm" onClick={() => api.toggle(s.id, 'blocked', 'do')}>
                  {s.blocked ? <><LockOpen /> {t('execute.unblock')}</> : <><Lock /> {t('execute.blockedBtn')}</>}
                </Button>
                {!s.steps.length && (
                  <Button size="sm" onClick={() => api.toggle(s.id, 'done', 'do')}>
                    {t('execute.finish')}
                  </Button>
                )}
              </div>
            )}
          </div>
        )}
      </section>
    )
  }

  return (
    <div className="max-w-[1000px] space-y-4">
      <div className="flex flex-wrap items-center gap-4">
        <Tabs value={order} onValueChange={(v) => setOrder(v as 'nota' | 'prazo')}>
          <TabsList>
            <TabsTrigger value="prazo">{t('execute.byDue')}</TabsTrigger>
            <TabsTrigger value="nota">{t('execute.byScore')}</TabsTrigger>
          </TabsList>
        </Tabs>
        <div className="flex items-center gap-2">
          <Switch id="so-minhas" checked={mine} onCheckedChange={setMine} />
          <Label htmlFor="so-minhas">{t('execute.mine')}</Label>
        </div>
      </div>
      {!running.length && !planned.length && <Empty>{mine ? t('execute.emptyMine') : t('execute.empty')}</Empty>}
      {running.length > 0 && <div className="space-y-2">{running.map((x) => <Group key={x.s.id} {...x} />)}</div>}
      {planned.length > 0 && (
        <div className="space-y-2">
          <h2 className="pt-2 text-sm font-semibold text-ink-3">{t('execute.planned')}</h2>
          {planned.map((x) => <Group key={x.s.id} {...x} />)}
        </div>
      )}
      <p className="text-xs text-muted-foreground">{t('common.today', { date: fmt(ctx.today) })}</p>
    </div>
  )
}
