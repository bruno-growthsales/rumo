import { useState } from 'react'
import type { Card, Solution } from '@/types'
import { api } from '@/lib/actions'
import { DECISION_COLOR, byRank, iceText, nota, priority, solScore } from '@/lib/rumo'
import { Button } from '@/components/ui/button'
import { Empty, Pill } from '../bits'
import { useProject } from '../context'

// Ideias na fila, da maior para a menor nota ICE.
export function Decide({ cards }: { cards: Card[] }) {
  const ctx = useProject()
  const [showLow, setShowLow] = useState(false)
  const mode = ctx.project.iceMode
  const rank = byRank(mode)
  const ideas = cards
    .filter((c) => c.stage < 3)
    .flatMap((c) => c.solutions.filter((s) => !s.inUse && !s.done).map((s) => ({ c, s })))
    .sort((a, b) => rank(a.s, b.s))
  const top = ideas.filter(({ s }) => ['Iniciar', 'Aguardar'].includes(priority(solScore(s, mode), mode)))
  const low = ideas.filter((x) => !top.includes(x))

  if (!ideas.length) return <Empty>Nenhuma ideia na fila. Crie um problema e anote as ideias para resolver.</Empty>

  const Row = ({ c, s, pos }: { c: Card; s: Solution; pos: number }) => {
    const sc = solScore(s, mode)
    return (
      <div className="flex items-center gap-3 border-b px-3 py-3 last:border-0 sm:px-4">
        <span className="w-6 text-right text-xs text-muted-foreground tabular-nums">{pos}</span>
        <button type="button" onClick={() => ctx.editSolution(c, s)} className="flex min-w-0 flex-1 items-center gap-3 text-left">
          <span className="w-12 text-lg font-semibold tabular-nums">{nota(sc, mode)}</span>
          <span className="min-w-0 flex-1">
            <span className="block truncate text-sm font-medium">{s.title}</span>
            <span className="block truncate text-xs text-muted-foreground">
              {c.title}
              {sc ? ` · ${iceText(s.ice, mode)}` : ' · dê as notas com o time'}
            </span>
          </span>
        </button>
        <Pill color={DECISION_COLOR[priority(sc, mode)]} className="hidden sm:inline-flex">{priority(sc, mode)}</Pill>
        {c.canEdit && (
          <Button variant="outline" size="sm" onClick={() => api.toggle(s.id, 'in_use', 'Decidir')}>
            Usar
          </Button>
        )}
      </div>
    )
  }

  return (
    <div className="max-w-[880px]">
      <div className="rounded-xl border bg-paper-3">
        {top.length ? top.map((x, i) => <Row key={x.s.id} {...x} pos={i + 1} />) : <p className="p-4 text-sm text-muted-foreground">Nenhuma ideia com nota para iniciar ou aguardar.</p>}
      </div>
      {low.length > 0 && (
        <>
          <Button variant="ghost" size="sm" className="mt-3" onClick={() => setShowLow(!showLow)}>
            {showLow ? 'Esconder' : `Sem nota ou não fazer · ${low.length}`}
          </Button>
          {showLow && (
            <div className="mt-2 rounded-xl border bg-paper-3 opacity-90">
              {low.map((x, i) => <Row key={x.s.id} {...x} pos={top.length + i + 1} />)}
            </div>
          )}
        </>
      )}
    </div>
  )
}
