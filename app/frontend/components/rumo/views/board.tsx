import { useState } from 'react'
import { Plus } from 'lucide-react'
import type { Card } from '@/types'
import { api } from '@/lib/actions'
import { byRank, cardScore, dueOf, fmt, lateSol, nota, openSols, progress, solScore, used } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Bar } from '../bits'
import { Faces } from '../person'
import { peopleOf, useProject } from '../context'

const HINTS = ['Problemas com ideias para avaliar', 'Escolha a solução e monte o plano', 'Quem faz o quê, até quando', 'Esperando o fim da medição', 'Deu certo? Fica o aprendizado']
const LIMIT = 8

export function Board({ cards, canceled }: { cards: Card[]; canceled: Card[] }) {
  const ctx = useProject()
  const [over, setOver] = useState<number | null>(null)
  const [expanded, setExpanded] = useState<Record<number, boolean>>({})
  const [showCanceled, setShowCanceled] = useState(false)
  const mode = ctx.project.iceMode

  return (
    <div>
      <div className="-mx-4 overflow-x-auto px-4 pb-4 md:-mx-6 md:px-6">
        <div className="grid min-w-[1100px] grid-cols-5 gap-3">
          {ctx.stageNames.slice(0, 5).map((name, i) => {
            const list = cards
              .filter((c) => c.stage === i)
              .sort((a, b) => (i < 3 ? cardScore(b, mode) - cardScore(a, mode) : 0))
            const shown = expanded[i] ? list : list.slice(0, LIMIT)
            return (
              <section
                key={name}
                aria-label={name}
                onDragOver={(e) => {
                  if (!ctx.permission.canMove) return
                  e.preventDefault()
                  setOver(i)
                }}
                onDragLeave={() => setOver(null)}
                onDrop={(e) => {
                  setOver(null)
                  const id = Number(e.dataTransfer.getData('text/plain'))
                  if (id) api.move(id, i, 'Quadro')
                }}
                className={cn('flex min-h-[320px] flex-col gap-2 rounded-xl bg-paper-2 p-2 transition-colors', over === i && 'bg-paper-4 ring-2 ring-ink/10')}
              >
                <div className="flex items-baseline justify-between px-1.5 pt-1">
                  <h2 className="text-[13px] font-semibold tracking-tight">{name}</h2>
                  <span className="text-xs text-muted-foreground tabular-nums">{list.length}</span>
                </div>
                {shown.map((c) => (
                  <BoardCard key={c.id} card={c} />
                ))}
                {list.length > LIMIT && (
                  <button type="button" className="h-9 rounded-md text-xs text-muted-foreground hover:bg-paper-4" onClick={() => setExpanded({ ...expanded, [i]: !expanded[i] })}>
                    {expanded[i] ? 'Mostrar menos' : `Mais ${list.length - LIMIT}`}
                  </button>
                )}
                {!list.length && <p className="px-2 py-6 text-center text-xs text-muted-foreground">{HINTS[i]}</p>}
              </section>
            )
          })}
        </div>
      </div>
      {canceled.length > 0 && (
        <div className="mt-2">
          <Button variant="ghost" size="sm" onClick={() => setShowCanceled(!showCanceled)}>
            {showCanceled ? 'Esconder cancelados' : `Cancelados · ${canceled.length}`}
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
  const mode = ctx.project.iceMode
  const sols = (used(c).length ? used(c) : [...c.solutions].sort(byRank(mode))).slice(0, 2)
  const more = (used(c).length ? used(c).length : c.solutions.length) - sols.length
  const [done, total] = progress(c)
  const due = dueOf(c)
  const late = c.stage === 2 && openSols(c).some((s) => lateSol(c, s, ctx.today))
  const owner = peopleOf(ctx, c.ownerId ? [c.ownerId] : [])
  const footer =
    c.stage === 0
      ? `${c.solutions.length} ${c.solutions.length === 1 ? 'ideia' : 'ideias'}`
      : c.stage === 3
        ? c.measureEnd ? `Medição até ${fmt(c.measureEnd)}` : 'Definir medição'
        : c.stage === 4
          ? c.hit || 'Sem resultado'
          : total ? `${done}/${total}${due ? ' · ' + fmt(due) : ''}` : 'Sem solução em uso'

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
                <span className="text-muted-foreground tabular-nums">{nota(solScore(s, mode), mode)}</span>
              </button>
            </li>
          ))}
          {more > 0 && <li className="px-1.5 text-xs text-muted-foreground">+{more}</li>}
        </ul>
      )}
      <div className="mt-2.5 flex items-center gap-2">
        {c.stage > 0 && c.stage < 5 && <Faces people={owner} need={c.stage === 1} />}
        <span className={cn('flex min-w-0 flex-1 items-center gap-2 text-xs', late ? 'text-terra-2' : 'text-muted-foreground')}>
          {c.stage === 2 && total > 0 && <Bar value={done} total={total} late={late} className="w-10" />}
          <span className="truncate">{footer}</span>
        </span>
        {c.canEdit && c.stage < 3 && (
          <button
            type="button"
            onClick={() => ctx.editSolution(c, null)}
            className="inline-flex size-7 items-center justify-center rounded-md text-muted-foreground opacity-0 group-hover:opacity-100 focus:opacity-100 hover:bg-paper-2"
            aria-label={c.stage === 0 ? `Nova ideia em ${c.title}` : `Nova solução em ${c.title}`}
          >
            <Plus className="size-4" aria-hidden="true" />
          </button>
        )}
      </div>
    </article>
  )
}
