import { useState, type ReactNode } from 'react'
import { ChevronDown, ChevronRight } from 'lucide-react'
import type { Card, Solution } from '@/types'
import { DECISION_COLOR, byRank, cardScore, decision, dueOf, lateSol, nota, progress, solScore } from '@/lib/rumo'
import type { Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'
import { Bar, DateRange, Pill } from '../bits'
import { Faces } from '../person'
import { areaName, peopleOf, useProject } from '../context'

const WIDTH: Record<string, string> = { etapa: '120px', ice: '60px', decisao: '100px', who: '90px', due: '150px', progresso: '120px', area: '130px', goal: '120px' }

// Lista agrupada por etapa. As colunas visíveis vêm da configuração do projeto.
export function ListView({ cards }: { cards: Card[] }) {
  const ctx = useProject()
  const { t, locale } = ctx.i18n
  const [closed, setClosed] = useState<Record<number, boolean>>({})
  const mode = ctx.project.iceMode
  const cols = ctx.project.board.listColumns
  const grid = { gridTemplateColumns: `minmax(240px,1fr) ${cols.map((c) => WIDTH[c] ?? '120px').join(' ')}` }

  const cardCells = (c: Card): Record<string, ReactNode> => {
    const [done, total] = progress(c)
    const score = cardScore(c, mode)
    return {
      etapa: <span className="text-xs text-ink-3">{ctx.stage(c.stage)}</span>,
      ice: <span className="text-xs tabular-nums text-ink-3">{nota(score, mode, locale)}</span>,
      decisao: <Pill color={DECISION_COLOR[decision(score, mode)]}>{t(`decisions.${decision(score, mode)}`)}</Pill>,
      who: <Faces people={peopleOf(ctx, c.ownerId ? [c.ownerId] : [])} />,
      due: <DateRange end={dueOf(c)} />,
      progresso: <span className="flex items-center gap-2 text-xs text-muted-foreground">{total ? <><Bar value={done} total={total} /> {done}/{total}</> : '–'}</span>,
      area: <span className="truncate text-xs text-ink-3">{areaName(ctx, c.areaId)}</span>,
      goal: <span className="truncate text-xs text-ink-3">{c.goal || '–'}</span>,
    }
  }
  const solCells = (c: Card, s: Solution): Record<string, ReactNode> => {
    const sc = solScore(s, mode)
    return {
      etapa: <span>{s.inUse ? (s.done ? t('sol.done') : s.blocked ? t('sol.blocked') : t('sol.inUse')) : t('sol.queued')}</span>,
      ice: <span className="tabular-nums">{nota(sc, mode, locale)}</span>,
      decisao: <Pill color={DECISION_COLOR[decision(sc, mode)]}>{t(`decisions.${decision(sc, mode)}`)}</Pill>,
      who: <Faces people={peopleOf(ctx, s.assigneeIds)} />,
      due: <DateRange start={s.effectiveStart} end={s.effectiveDue} late={lateSol(c, s, ctx.today)} />,
      progresso: <span>{s.steps.length ? t('n.steps', { done: s.steps.filter((x) => x.done).length, count: s.steps.length }) : ''}</span>,
      area: <span />,
      goal: <span />,
    }
  }

  return (
    <div className="-mx-4 overflow-x-auto px-4 md:-mx-6 md:px-6">
      <div className="min-w-[1000px] rounded-xl border bg-paper-3">
        <div className="grid items-center gap-3 border-b px-4 py-2 text-xs text-muted-foreground" style={grid}>
          <span>{t('list.columns.problem')}</span>
          {cols.map((c) => <span key={c}>{t(`list.columns.${c}` as Key)}</span>)}
        </div>
        {[0, 1, 2, 3, 4].map((i) => {
          const list = cards.filter((c) => c.stage === i).sort((a, b) => cardScore(b, mode) - cardScore(a, mode))
          if (!list.length) return null
          return (
            <section key={i} aria-label={ctx.stage(i)}>
              <div className="flex items-center gap-2 bg-paper-2 px-4 py-1.5">
                <h2 className="text-xs font-semibold">{ctx.stage(i)}</h2>
                <span className="text-xs text-muted-foreground">{list.length}</span>
              </div>
              {list.map((c) => {
                const open = !closed[c.id]
                const cells = cardCells(c)
                return (
                  <div key={c.id} className="border-b last:border-0">
                    <div className="grid items-center gap-3 px-4 py-2 text-sm" style={grid}>
                      <div className="flex min-w-0 items-center gap-1">
                        <button type="button" className="inline-flex size-7 items-center justify-center rounded-md hover:bg-paper-2" onClick={() => setClosed({ ...closed, [c.id]: open })} aria-expanded={open} aria-label={open ? t('list.collapse') : t('list.expand')}>
                          {open ? <ChevronDown className="size-4" /> : <ChevronRight className="size-4" />}
                        </button>
                        <button type="button" className="truncate text-left font-medium hover:underline" onClick={() => ctx.openCard(c.id)}>
                          {c.title}
                        </button>
                      </div>
                      {cols.map((k) => <span key={k} className="min-w-0">{cells[k]}</span>)}
                    </div>
                    {open &&
                      [...c.solutions].sort((a, b) => Number(b.inUse) - Number(a.inUse) || byRank(mode)(a, b)).map((s) => {
                        const sc = solCells(c, s)
                        return (
                          <div key={s.id} className="grid items-center gap-3 px-4 py-1.5 text-xs text-ink-3" style={grid}>
                            <button type="button" onClick={() => ctx.editSolution(c, s)} className={cn('truncate pl-9 text-left hover:underline', s.done && 'line-through decoration-muted-2', !s.inUse && 'text-muted-foreground')}>
                              {s.title}
                            </button>
                            {cols.map((k) => <span key={k} className="min-w-0">{sc[k]}</span>)}
                          </div>
                        )
                      })}
                  </div>
                )
              })}
            </section>
          )
        })}
      </div>
    </div>
  )
}
