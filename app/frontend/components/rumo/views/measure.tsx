import type { Card } from '@/types'
import { day, num, pc } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Empty, Pill } from '../bits'
import { useProject } from '../context'

// Deu certo? Meta contra resultado de cada card medido.
export function Measure({ cards }: { cards: Card[] }) {
  const ctx = useProject()
  const { t, fmt, range } = ctx.i18n
  const list = cards.filter((c) => c.stage === 3 || c.stage === 4).sort((a, b) => a.stage - b.stage || (a.measureEnd || '').localeCompare(b.measureEnd || ''))
  if (!list.length) return <Empty>{t('measure.empty')}</Empty>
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
          <section key={c.id} className="flex flex-col gap-3 border-t-2 border-ink pt-4">
            <div>
              <button type="button" onClick={() => ctx.openCard(c.id)} className="text-left text-sm font-semibold hover:underline">
                {c.title}
              </button>
              <p className="mt-0.5 text-xs text-muted-foreground">{ctx.all ? `${ctx.scopeOf(c).name} · ` : ''}{c.kpi || t('measure.noKpi')}</p>
            </div>
            <div className="space-y-1.5">
              <div className="flex justify-between text-xs">
                <span className="text-ink-3">{t('measure.goal', { value: c.goal || '–' })}</span>
                <span className={cn('font-medium', fin && (c.hit === 'hit' ? 'text-ok-fg' : 'text-danger-2'))}>{fin ? t('measure.real', { value: c.resultReal || '–' }) : t('measure.period', { value: range(c.measureStart, c.measureEnd) || t('measure.define') })}</span>
              </div>
              {fin && g !== null && r !== null ? (
                <div className="relative h-2 rounded-full bg-paper-4" role="img" aria-label={`${t('measure.goal', { value: c.goal })}, ${t('measure.real', { value: c.resultReal })}`}>
                  <span className={cn('absolute inset-y-0 left-0 rounded-full', c.hit === 'hit' ? 'bg-ok' : 'bg-danger')} style={{ width: pc((r / max) * 100) }} />
                  <span className="absolute -top-1 h-4 w-0.5 bg-ink" style={{ left: pc((g / max) * 100) }} />
                </div>
              ) : (
                <div className="relative h-2 rounded-full bg-paper-4" role="img" aria-label={left > 0 ? t('measure.left', { days: t('n.days', { count: left }) }) : t('measure.ended', { date: fmt(c.measureEnd) })}>
                  <span className="absolute inset-y-0 left-0 rounded-full bg-ink" style={{ width: pc((elapsed / span) * 100) }} />
                </div>
              )}
            </div>
            <div className="mt-auto flex flex-wrap items-center gap-2">
              {fin ? <Pill color={c.hit === 'hit' ? 'verde' : 'terracota'}>{c.hit ? t(`hits.${c.hit}`) : t('measure.noHit')}</Pill> : <Pill color="cinza">{left > 0 ? t('measure.left', { days: t('n.days', { count: left }) }) : t('measure.ended', { date: fmt(c.measureEnd) })}</Pill>}
              {ask && c.canEdit && (
                <Button variant="outline" size="sm" onClick={() => ctx.openCard(c.id)}>
                  {t('measure.record')}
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
