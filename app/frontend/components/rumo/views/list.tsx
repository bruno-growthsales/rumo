import { useState } from 'react'
import { ChevronDown, ChevronRight } from 'lucide-react'
import type { Card } from '@/types'
import { DECISION_COLOR, byRank, cardScore, dueOf, lateSol, nota, priority, progress, solScore } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { Bar, DateRange, Pill } from '../bits'
import { Faces } from '../person'
import { areaName, peopleOf, useProject } from '../context'

const GRID = 'grid grid-cols-[minmax(240px,1fr)_120px_60px_100px_90px_150px_120px_130px] items-center gap-3'

export function ListView({ cards }: { cards: Card[] }) {
  const ctx = useProject()
  const [closed, setClosed] = useState<Record<number, boolean>>({})
  const mode = ctx.project.iceMode

  return (
    <div className="-mx-4 overflow-x-auto px-4 md:-mx-6 md:px-6">
      <div className="min-w-[1100px] rounded-xl border bg-paper-3">
        <div className={cn(GRID, 'border-b px-4 py-2 text-xs text-muted-foreground')}>
          <span>Problema, ideias e soluções</span>
          <span>Etapa</span>
          <span>ICE</span>
          <span>Decisão</span>
          <span>Responsável</span>
          <span>Prazo</span>
          <span>Andamento</span>
          <span>Área</span>
        </div>
        {ctx.stageNames.slice(0, 5).map((name, i) => {
          const list = cards.filter((c) => c.stage === i).sort((a, b) => cardScore(b, mode) - cardScore(a, mode))
          if (!list.length) return null
          return (
            <section key={name} aria-label={name}>
              <div className="flex items-center gap-2 bg-paper-2 px-4 py-1.5">
                <h2 className="text-xs font-semibold">{name}</h2>
                <span className="text-xs text-muted-foreground">{list.length}</span>
              </div>
              {list.map((c) => {
                const [done, total] = progress(c)
                const open = !closed[c.id]
                const score = cardScore(c, mode)
                return (
                  <div key={c.id} className="border-b last:border-0">
                    <div className={cn(GRID, 'px-4 py-2 text-sm')}>
                      <div className="flex min-w-0 items-center gap-1">
                        <button type="button" className="inline-flex size-7 items-center justify-center rounded-md hover:bg-paper-2" onClick={() => setClosed({ ...closed, [c.id]: open })} aria-expanded={open} aria-label={open ? 'Recolher' : 'Expandir'}>
                          {open ? <ChevronDown className="size-4" /> : <ChevronRight className="size-4" />}
                        </button>
                        <button type="button" className="truncate text-left font-medium hover:underline" onClick={() => ctx.openCard(c.id)}>
                          {c.title}
                        </button>
                      </div>
                      <span className="text-xs text-ink-3">{name}</span>
                      <span className="text-xs tabular-nums text-ink-3">{nota(score, mode)}</span>
                      <Pill color={DECISION_COLOR[priority(score, mode)]}>{priority(score, mode)}</Pill>
                      <Faces people={peopleOf(ctx, c.ownerId ? [c.ownerId] : [])} />
                      <DateRange end={dueOf(c)} />
                      <span className="flex items-center gap-2 text-xs text-muted-foreground">{total ? <><Bar value={done} total={total} /> {done}/{total}</> : '–'}</span>
                      <span className="truncate text-xs text-ink-3">{areaName(ctx, c.areaId)}</span>
                    </div>
                    {open &&
                      [...c.solutions].sort((a, b) => Number(b.inUse) - Number(a.inUse) || byRank(mode)(a, b)).map((s) => {
                        const sc = solScore(s, mode)
                        return (
                          <div key={s.id} className={cn(GRID, 'px-4 py-1.5 text-xs text-ink-3')}>
                            <button type="button" onClick={() => ctx.editSolution(c, s)} className={cn('truncate pl-9 text-left hover:underline', s.done && 'line-through decoration-muted-2', !s.inUse && 'text-muted-foreground')}>
                              {s.title}
                            </button>
                            <span>{s.inUse ? (s.done ? 'Concluída' : s.blocked ? 'Travada' : 'Em uso') : 'Na fila'}</span>
                            <span className="tabular-nums">{nota(sc, mode)}</span>
                            <Pill color={DECISION_COLOR[priority(sc, mode)]}>{priority(sc, mode)}</Pill>
                            <Faces people={peopleOf(ctx, s.assigneeIds)} />
                            <DateRange start={s.effectiveStart} end={s.effectiveDue} late={lateSol(c, s, ctx.today)} />
                            <span>{s.steps.length ? `${s.steps.filter((x) => x.done).length}/${s.steps.length} passos` : ''}</span>
                            <span />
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
