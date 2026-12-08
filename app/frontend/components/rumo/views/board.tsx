import { useState } from 'react'
import { MessageSquare, Plus } from 'lucide-react'
import type { Card } from '@/types'
import { api } from '@/lib/actions'
import { COLORS, byRank, cardScore, dueOf, lateSol, nota, openSols, progress, solScore, used } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Bar } from '../bits'
import { Faces } from '../person'
import { peopleOf, useProject } from '../context'

const LIMIT = 8
export type Order = 'score' | 'manual'

// Kanban. Arrastar para outra coluna muda a etapa; na ordem manual,
// arrastar dentro da coluna muda a posição (só gestores).
export function Board({ cards, canceled, order }: { cards: Card[]; canceled: Card[]; order: Order }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const [over, setOver] = useState<{ col: number; before: number | null } | null>(null)
  const [expanded, setExpanded] = useState<Record<number, boolean>>({})
  const [showCanceled, setShowCanceled] = useState(false)
  const mode = ctx.project.iceMode
  const manual = order === 'manual'

  const columnCards = (i: number) =>
    cards.filter((c) => c.stage === i).sort((a, b) => (manual ? a.position - b.position || a.id - b.id : i < 3 ? cardScore(b, mode) - cardScore(a, mode) : 0))

  const drop = (col: number, before: number | null, id: number) => {
    const card = cards.find((c) => c.id === id)
    if (!card) return
    if (card.stage !== col) return api.move(id, col, 'board')
    if (!manual || !ctx.permission.manager) return
    const ids = columnCards(col).map((c) => c.id).filter((x) => x !== id)
    const at = before === null ? ids.length : ids.indexOf(before)
    ids.splice(at < 0 ? ids.length : at, 0, id)
    api.reorderCards(ctx.project.id, ids)
  }

  return (
    <div>
      <div className="-mx-4 overflow-x-auto px-4 pb-4 md:-mx-6 md:px-6">
        <div className="grid min-w-[1100px] grid-cols-5 gap-3">
          {[0, 1, 2, 3, 4].map((i) => {
            const list = columnCards(i)
            const shown = expanded[i] ? list : list.slice(0, LIMIT)
            const color = ctx.project.board.stages[i]?.color ?? 'cinza'
            return (
              <section
                key={i}
                aria-label={ctx.stage(i)}
                onDragOver={(e) => {
                  if (!ctx.permission.canMove) return
                  e.preventDefault()
                  if (over?.col !== i) setOver({ col: i, before: null })
                }}
                onDragLeave={(e) => !e.currentTarget.contains(e.relatedTarget as Node) && setOver(null)}
                onDrop={(e) => {
                  e.preventDefault()
                  const id = Number(e.dataTransfer.getData('text/plain'))
                  const before = over?.before ?? null
                  setOver(null)
                  if (id) drop(i, before, id)
                }}
                className={cn('flex min-h-[320px] flex-col gap-2 rounded-xl bg-paper-2 p-2 transition-colors', over?.col === i && 'bg-paper-4 ring-2 ring-brand/30')}
              >
                <div className="flex items-center justify-between px-1.5 pt-1">
                  <h2 className="flex items-center gap-2 text-[13px] font-semibold tracking-tight">
                    <span className="size-2 rounded-full" style={{ background: COLORS[color].dot }} aria-hidden="true" />
                    {ctx.stage(i)}
                  </h2>
                  <span className="text-xs text-muted-foreground tabular-nums">{list.length}</span>
                </div>
                {shown.map((c) => (
                  <div
                    key={c.id}
                    onDragOver={(e) => {
                      if (!manual) return
                      e.preventDefault()
                      e.stopPropagation()
                      if (over?.before !== c.id) setOver({ col: i, before: c.id })
                    }}
                    className={cn(manual && over?.col === i && over.before === c.id && 'border-t-2 border-brand pt-1')}
                  >
                    <BoardCard card={c} />
                  </div>
                ))}
                {list.length > LIMIT && (
                  <button type="button" className="h-9 rounded-md text-xs text-muted-foreground hover:bg-paper-4" onClick={() => setExpanded({ ...expanded, [i]: !expanded[i] })}>
                    {expanded[i] ? t('common.showLess') : t('common.moreN', { count: list.length - LIMIT })}
                  </button>
                )}
                {!list.length && <p className="px-2 py-6 text-center text-xs text-muted-foreground">{ctx.i18n.list('stageHints')[i]}</p>}
              </section>
            )
          })}
        </div>
      </div>
      {canceled.length > 0 && (
        <div className="mt-2">
          <Button variant="ghost" size="sm" onClick={() => setShowCanceled(!showCanceled)}>
            {showCanceled ? t('board.hideCanceled') : t('board.canceled', { count: canceled.length })}
          </Button>
          {showCanceled && (
            <div className="mt-2 flex flex-wrap gap-2">
              {canceled.map((c) => (
                <button key={c.id} type="button" onClick={() => ctx.openCard(c.id)} className="flex max-w-[320px] flex-col rounded-lg border bg-paper-3 px-3 py-2 text-left">
                  <span className="truncate text-sm text-ink-3 line-through decoration-muted-2">{c.title}</span>
                  <span className="truncate text-xs text-muted-foreground">{c.cancelReason}</span>
                </button>
              ))}
            </div>
          )}
        </div>
      )}
    </div>
  )
}

function BoardCard({ card: c }: { card: Card }) {
  const ctx = useProject()
  const { t, fmt, locale } = ctx.i18n
  const mode = ctx.project.iceMode
  const sols = (used(c).length ? used(c) : [...c.solutions].sort(byRank(mode))).slice(0, 2)
  const more = (used(c).length ? used(c).length : c.solutions.length) - sols.length
  const [done, total] = progress(c)
  const due = dueOf(c)
  const late = c.stage === 2 && openSols(c).some((s) => lateSol(c, s, ctx.today))
  const owner = peopleOf(ctx, c.ownerId ? [c.ownerId] : [])
  const footer =
    c.stage === 0
      ? t('n.ideas', { count: c.solutions.length })
      : c.stage === 3
        ? c.measureEnd ? t('board.measureUntil', { date: fmt(c.measureEnd) }) : t('board.defineMeasure')
        : c.stage === 4
          ? c.hit ? t(`hits.${c.hit}`) : t('board.noResult')
          : total ? `${done}/${total}${due ? ' · ' + fmt(due) : ''}` : t('board.noSolution')

  return (
    <article
      draggable={ctx.permission.canMove}
      onDragStart={(e) => {
        e.dataTransfer.setData('text/plain', String(c.id))
        e.dataTransfer.effectAllowed = 'move'
      }}
      className="group rounded-lg border border-line bg-paper-3 p-3 shadow-card transition-shadow hover:shadow-md"
    >
      <button type="button" onClick={() => ctx.openCard(c.id)} className="block w-full text-left text-[13.5px] leading-snug font-medium text-ink">
        {c.title}
      </button>
      {sols.length > 0 && (
        <ul className="mt-2 space-y-1">
          {sols.map((s) => (
            <li key={s.id}>
              <button type="button" onClick={() => ctx.editSolution(c, s)} className="flex w-full items-center gap-2 rounded-md px-1.5 py-1 text-left text-xs text-ink-3 hover:bg-paper-2">
                <span className={cn('flex-1 truncate', s.done && 'line-through decoration-muted-2')}>{s.title}</span>
                <span className="text-muted-foreground tabular-nums">{nota(solScore(s, mode), mode, locale)}</span>
              </button>
            </li>
          ))}
          {more > 0 && <li className="px-1.5 text-xs text-muted-foreground">+{more}</li>}
        </ul>
      )}
      <div className="mt-2.5 flex items-center gap-2">
        {c.stage > 0 && c.stage < 5 && <Faces people={owner} need={c.stage === 1} />}
        <span className={cn('flex min-w-0 flex-1 items-center gap-2 text-xs', late ? 'text-danger-2' : 'text-muted-foreground')}>
          {c.stage === 2 && total > 0 && <Bar value={done} total={total} late={late} className="w-10" />}
          <span className="truncate">{footer}</span>
        </span>
        {c.commentCount > 0 && <span className="inline-flex items-center gap-1 text-xs text-muted-foreground" aria-label={t('n.comments', { count: c.commentCount })}><MessageSquare className="size-3.5" aria-hidden="true" />{c.commentCount}</span>}
        {c.canEdit && c.stage < 3 && (
          <button
            type="button"
            onClick={() => ctx.editSolution(c, null)}
            className="inline-flex size-7 items-center justify-center rounded-md text-muted-foreground opacity-0 group-hover:opacity-100 focus:opacity-100 hover:bg-paper-2"
            aria-label={c.stage === 0 ? t('board.newIdeaIn', { title: c.title }) : t('board.newSolutionIn', { title: c.title })}
          >
            <Plus className="size-4" aria-hidden="true" />
          </button>
        )}
      </div>
    </article>
  )
}
