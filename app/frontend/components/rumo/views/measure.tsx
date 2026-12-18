import { useState } from 'react'
import type { Card } from '@/types'
import { day, missing, num, pc } from '@/lib/rumo'
import { api } from '@/lib/actions'
import type { Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover'
import { Empty, Pill } from '../bits'
import { useProject } from '../context'

// Registro rápido do resultado, sem abrir o card: valor medido e se bateu a meta.
function RecordResult({ card }: { card: Card }) {
  const { t } = useProject().i18n
  const [open, setOpen] = useState(false)
  const [real, setReal] = useState(card.resultReal || '')
  const [hit, setHit] = useState(card.hit || '')
  const f = (k: string) => t(`card.fields.${k}` as Key)
  const id = `real-${card.id}`
  // Reabrir parte do que está salvo, não do rascunho anterior.
  const toggle = (v: boolean) => {
    if (v) { setReal(card.resultReal || ''); setHit(card.hit || '') }
    setOpen(v)
  }
  const save = () => {
    api.updateCard(card.id, { result_real: real.trim(), hit }, 'measure')
    setOpen(false)
  }
  return (
    <Popover open={open} onOpenChange={toggle}>
      <PopoverTrigger asChild>
        <Button variant="outline" size="sm" aria-label={t('measure.recordFor', { title: card.title })}>
          {t('measure.record')}
        </Button>
      </PopoverTrigger>
      <PopoverContent align="start" className="w-72">
        <form className="grid gap-3" onSubmit={(e) => { e.preventDefault(); save() }}>
          <div className="grid gap-1.5">
            <Label htmlFor={id}>{f('real')}</Label>
            <Input id={id} autoFocus value={real} onChange={(e) => setReal(e.target.value)} placeholder={card.goal ? t('measure.goal', { value: card.goal }) : f('realHint')} />
          </div>
          <div className="grid gap-1.5">
            <span className="text-sm font-medium">{f('hit')}</span>
            <div className="flex flex-wrap gap-2" role="radiogroup" aria-label={f('hit')}>
              {(['hit', 'missed'] as const).map((h) => (
                <Button key={h} type="button" size="sm" role="radio" aria-checked={hit === h} variant={hit === h ? 'default' : 'outline'} onClick={() => setHit(hit === h ? '' : h)}>
                  {t(`hits.${h}`)}
                </Button>
              ))}
            </div>
          </div>
          <Button type="submit" size="sm" disabled={!real.trim() && !hit}>
            {t('measure.save')}
          </Button>
        </form>
      </PopoverContent>
    </Popover>
  )
}

// Deu certo? Meta contra resultado de cada card medido.
export function Measure({ cards }: { cards: Card[] }) {
  const ctx = useProject()
  const { t, fmt, range } = ctx.i18n
  const list = cards.filter((c) => c.stage === 3 || c.stage === 4).sort((a, b) => a.stage - b.stage || (a.measureEnd || '').localeCompare(b.measureEnd || ''))
  if (!list.length) return <Empty hint={t('emptyState.measure')} action={{ label: t('emptyState.toDo'), href: `${ctx.base}/fazer` }}>{t('measure.empty')}</Empty>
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
        // Fora do modo trava, o resultado pode ser registrado antes do fim da medição.
        const ask = !fin && ((c.measureEnd && left <= 0) || ctx.scopeOf(c).lockMode !== 'strict')
        // Finalizar daqui quando a etapa deixa: no modo trava, só sem nada faltando;
        // no aviso, o servidor recusa e a tela pede a justificativa (SkipDialog).
        const finish = c.stage === 3 && c.canMove && (!missing(c).length || ctx.taskOf(c) || ctx.scopeOf(c).lockMode !== 'strict')
        // Com resultado registrado o gráfico compara com a meta; antes disso, mostra o tempo de medição.
        const scored = r !== null
        const timeLabel = left > 0 ? t('measure.left', { days: t('n.days', { count: left }) }) : t('measure.ended', { date: fmt(c.measureEnd) })
        return (
          <section key={c.id} className="flex flex-col gap-3 border-t-2 border-ink pt-4">
            <div>
              <button type="button" onClick={() => ctx.openCard(c.id)} className="text-left text-sm font-semibold hover:underline">
                {c.title}
              </button>
              <p className="mt-0.5 text-xs text-muted-foreground">{ctx.all ? `${ctx.scopeOf(c).name} · ` : ''}{c.metrics.map((m) => m.name).join(', ') || c.kpi || t('measure.noKpi')}</p>
            </div>
            <div className="space-y-1.5">
              <div className="flex justify-between text-xs">
                <span className="text-ink-3">{t('measure.goal', { value: c.goal || '–' })}</span>
                <span className={cn('font-medium', fin && (c.hit === 'hit' ? 'text-ok-fg' : 'text-danger-2'))}>{fin || scored ? t('measure.real', { value: c.resultReal || '–' }) : t('measure.period', { value: range(c.measureStart, c.measureEnd) || t('measure.define') })}</span>
              </div>
              {scored ? (
                <div className="relative h-2 rounded-full bg-paper-4" role="img" aria-label={[c.goal && t('measure.goal', { value: c.goal }), t('measure.real', { value: c.resultReal })].filter(Boolean).join(', ')}>
                  <span className={cn('absolute inset-y-0 left-0 rounded-full', !fin ? 'bg-ink' : c.hit === 'hit' ? 'bg-ok' : 'bg-danger')} style={{ width: pc((r / max) * 100) }} />
                  {/* Traço da meta, na cor de destaque do Rumo. */}
                  {g !== null && <span data-goal="" className="absolute -top-1 h-4 w-0.5 rounded-full bg-brand" style={{ left: pc((g / max) * 100) }} />}
                </div>
              ) : (
                <div className="relative h-2 rounded-full bg-paper-4" role="img" aria-label={timeLabel}>
                  <span className="absolute inset-y-0 left-0 rounded-full bg-ink" style={{ width: pc((elapsed / span) * 100) }} />
                </div>
              )}
            </div>
            <div className="mt-auto flex flex-wrap items-center gap-2">
              {fin ? <Pill color={c.hit === 'hit' ? 'verde' : 'terracota'}>{c.hit ? t(`hits.${c.hit}`) : t('measure.noHit')}</Pill> : <Pill color="cinza">{timeLabel}</Pill>}
              {ask && c.canEdit && <RecordResult card={c} />}
              {finish && (
                <Button size="sm" onClick={() => api.move(c.id, 4, 'measure')} aria-label={t('measure.finishFor', { title: c.title })}>
                  {t('measure.finish')}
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
