import type { Card } from '@/types'
import { day, fmt, num, pc, range } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Empty, Pill } from '../bits'
import { useProject } from '../context'

// Deu certo? Meta contra resultado de cada card medido.
export function Measure({ cards }: { cards: Card[] }) {
  const ctx = useProject()
  const list = cards.filter((c) => c.stage === 3 || c.stage === 4).sort((a, b) => a.stage - b.stage || (a.measureEnd || '').localeCompare(b.measureEnd || ''))
  if (!list.length) return <Empty>Nenhum card em medição ou finalizado ainda.</Empty>
  const now = day(ctx.today)

  return (
    <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
      {list.map((c) => {
        const fin = c.stage === 4
        const g = num(c.goal)
        const r = num(c.resultReal)
        const span = c.measureStart && c.measureEnd ? day(c.measureEnd) - day(c.measureStart) || 1 : 1
        const elapsed = c.measureStart ? Math.min(span, Math.max(0, now - day(c.measureStart))) : 0
        const left = c.measureEnd ? day(c.measureEnd) - now : 0
        const max = Math.max(g || 0, r || 0) * 1.25 || 1
        const ask = !fin && c.measureEnd && left <= 0
        return (
          <section key={c.id} className="flex flex-col gap-3 rounded-xl border bg-paper-3 p-4">
            <div>
              <button type="button" onClick={() => ctx.openCard(c.id)} className="text-left text-sm font-semibold hover:underline">
                {c.title}
              </button>
              <p className="mt-0.5 text-xs text-muted-foreground">{c.kpi || 'KPI não definido'}</p>
            </div>
            <div className="space-y-1.5">
              <div className="flex justify-between text-xs">
                <span className="text-ink-3">Meta: {c.goal || '–'}</span>
                <span className={cn('font-medium', fin && (c.hit === 'Atingiu' ? 'text-ok' : 'text-terra-2'))}>{fin ? `Real: ${c.resultReal || '–'}` : `Medição: ${range(c.measureStart, c.measureEnd) || 'definir'}`}</span>
              </div>
              {fin && g !== null && r !== null ? (
                <div className="relative h-2 rounded-full bg-paper-4" role="img" aria-label={`Meta ${c.goal}, resultado ${c.resultReal}`}>
                  <span className={cn('absolute inset-y-0 left-0 rounded-full', c.hit === 'Atingiu' ? 'bg-ok' : 'bg-terra')} style={{ width: pc((r / max) * 100) }} />
                  <span className="absolute -top-1 h-4 w-0.5 bg-ink" style={{ left: pc((g / max) * 100) }} />
                </div>
              ) : (
                <div className="relative h-2 rounded-full bg-paper-4" role="img" aria-label={`Medição: ${left > 0 ? `faltam ${left} dias` : 'encerrada'}`}>
                  <span className="absolute inset-y-0 left-0 rounded-full bg-ink" style={{ width: pc((elapsed / span) * 100) }} />
                </div>
              )}
            </div>
            <div className="mt-auto flex flex-wrap items-center gap-2">
              {fin ? <Pill color={c.hit === 'Atingiu' ? 'verde' : 'terracota'}>{c.hit || 'Sem atingimento'}</Pill> : <Pill color="cinza">{left > 0 ? `Faltam ${left} dias` : `Encerrada em ${fmt(c.measureEnd)}`}</Pill>}
              {ask && c.canEdit && (
                <Button variant="outline" size="sm" onClick={() => ctx.openCard(c.id)}>
                  Registrar resultado
                </Button>
              )}
            </div>
            {c.learned && <p className="border-t pt-2 text-xs text-ink-3">{c.learned}</p>}
          </section>
        )
      })}
    </div>
  )
}
