import { useEffect, useState } from 'react'
import { ChevronDown, ChevronRight, Plus, Search, TrendingUp, X } from 'lucide-react'
import type { Card } from '@/types'
import { api, send } from '@/lib/actions'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover'
import { DateRange } from './bits'
import { useProject } from './context'

// Pedido para abrir a seção que tem o campo (o "falta" leva até ele mesmo recolhido).
export const REVEAL_FIELD = 'rumo:reveal-field'
const FIELDS = ['kpi', 'goal', 'measure_start', 'measure_end', 'pivot']

type Choice = { id: number; name: string; unit: string | null; objective: string | null; target: number; current: number }

const num = (locale: string, n: number) => new Intl.NumberFormat(locale, { maximumFractionDigits: 2 }).format(n)

// Resultado esperado (o antigo "Plano"): a métrica das Metas que o card move, o valor
// esperado nela e o período de medição. Só no card raiz dos problemas, a partir do Planejamento.
// missing: campos que faltam (só chega preenchido depois que a pessoa tenta avançar).
export function Outcome({ card, missing }: { card: Card; missing: Set<string> }) {
  const ctx = useProject()
  const { t, range, locale } = ctx.i18n
  const [open, setOpen] = useState(card.stage === 1)
  const [legacy, setLegacy] = useState(!!card.kpi)
  useEffect(() => {
    setOpen(card.stage === 1)
    setLegacy(!!card.kpi)
  }, [card.id])
  // Item do "falta" com campo daqui: abre a seção antes de rolar até ele.
  useEffect(() => {
    const onReveal = (e: Event) => FIELDS.includes(String((e as CustomEvent).detail)) && setOpen(true)
    window.addEventListener(REVEAL_FIELD, onReveal)
    return () => window.removeEventListener(REVEAL_FIELD, onReveal)
  }, [])
  const canEdit = card.canEdit && card.stage !== 5
  const metric = card.metrics[0]
  const unit = metric?.unit ?? ''
  const need = (f: string) => missing.has(f)
  const pending = FIELDS.filter(need).length
  const summary = [card.metrics.map((m) => m.name).join(', ') || card.kpi, card.goal && [card.goal, unit].filter(Boolean).join(' '), range(card.measureStart, card.measureEnd)].filter(Boolean).join(' · ')

  return (
    <section className="border-t pt-1" aria-label={t('outcome.title')}>
      <button type="button" className="flex min-h-11 w-full items-center gap-2 text-left text-sm hover:text-ink" aria-expanded={open} onClick={() => setOpen(!open)}>
        {open ? <ChevronDown className="size-4 shrink-0 text-muted-foreground" aria-hidden="true" /> : <ChevronRight className="size-4 shrink-0 text-muted-foreground" aria-hidden="true" />}
        <span className="font-semibold">{t('outcome.title')}</span>
        {!open && summary && <span className="min-w-0 flex-1 truncate text-ink-3">{summary}</span>}
        {pending > 0 && <span className="ml-auto size-2 shrink-0 rounded-full bg-danger" aria-hidden="true" />}
      </button>
      {open && (
        <div className="grid gap-4 pt-1 pb-5 pl-6">
          <div className="grid gap-1.5" data-field="kpi">
            <span className={cn('text-sm font-medium', need('kpi') && 'text-danger-2')}>{t('outcome.metric')}</span>
            {card.metrics.length > 0 && (
              <ul className="grid gap-1.5">
                {card.metrics.map((m) => (
                  <li key={m.linkId} className="flex items-center gap-3 rounded-lg border border-line bg-paper-3 py-2 pr-1.5 pl-3">
                    <TrendingUp className="size-4 shrink-0 text-brand" aria-hidden="true" />
                    <span className="min-w-0 flex-1">
                      <span className="block truncate text-sm font-medium">{m.name}</span>
                      <span className="block text-xs text-muted-foreground tabular-nums">
                        {t('outcome.now', { value: [num(locale, m.current), m.unit].filter(Boolean).join(' ') })} · {t('outcome.target', { value: [num(locale, m.target), m.unit].filter(Boolean).join(' ') })}
                      </span>
                    </span>
                    {canEdit && (
                      <Button variant="ghost" size="icon-xs" aria-label={t('outcome.unlink', { name: m.name })} onClick={() => send('delete', `/metas/iniciativas/${m.linkId}`, {}, { via: ctx.via })}>
                        <X />
                      </Button>
                    )}
                  </li>
                ))}
              </ul>
            )}
            {canEdit && <MetricPicker card={card} need={need('kpi') && !card.metrics.length} onLegacy={legacy ? undefined : () => setLegacy(true)} />}
            {legacy && <LegacyKpi card={card} need={need('kpi') && !card.metrics.length} />}
          </div>

          <div className="grid gap-4 sm:grid-cols-2">
            <div className="grid gap-1.5" data-field="goal">
              <Label htmlFor="f-goal" className={cn(need('goal') && 'text-danger-2')}>{t('outcome.goal')}</Label>
              <GoalInput card={card} unit={unit} need={need('goal')} disabled={!canEdit} />
            </div>
            <div className="grid gap-1.5" data-field="measure_end">
              <span className={cn('text-sm font-medium', (need('measure_start') || need('measure_end')) && 'text-danger-2')}>{t('outcome.measure')}</span>
              <div className="flex h-9 items-center">
                <DateRange name={t('outcome.measure')} start={card.measureStart} end={card.measureEnd} need={need('measure_end')} onChange={canEdit ? (a, b) => api.updateCard(card.id, { measure_start: a, measure_end: b }, ctx.via) : undefined} />
              </div>
            </div>
          </div>

          <div className="grid gap-1.5" data-field="pivot">
            <Label htmlFor="f-pivot">{t('card.fields.pivot')}</Label>
            <SaveOnBlur id="f-pivot" card={card} field="pivot" value={card.pivot} hint={t('card.fields.pivotHint')} disabled={!canEdit} />
          </div>
        </div>
      )}
    </section>
  )
}

// Input que salva ao sair ou com Enter, só se mudou.
function SaveOnBlur({ id, card, field, value, hint, disabled, need, className }: { id: string; card: Card; field: string; value: string | null; hint?: string; disabled?: boolean; need?: boolean; className?: string }) {
  const ctx = useProject()
  const [v, setV] = useState(value ?? '')
  useEffect(() => setV(value ?? ''), [value])
  return (
    <Input
      id={id}
      value={v}
      disabled={disabled}
      placeholder={hint}
      aria-invalid={need || undefined}
      className={cn('bg-paper-3', className)}
      onChange={(e) => setV(e.target.value)}
      onBlur={() => v !== (value ?? '') && api.updateCard(card.id, { [field]: v }, ctx.via)}
      onKeyDown={(e) => e.key === 'Enter' && (e.target as HTMLInputElement).blur()}
    />
  )
}

// Valor esperado com a unidade da métrica ao lado ("85 %", "1200 pedidos").
function GoalInput({ card, unit, need, disabled }: { card: Card; unit: string; need: boolean; disabled: boolean }) {
  const { t } = useProject().i18n
  return (
    <div className="relative">
      <SaveOnBlur id="f-goal" card={card} field="goal" value={card.goal} hint={t('outcome.goalHint')} disabled={disabled} need={need} className={cn(unit && 'pr-16')} />
      {unit && <span className="pointer-events-none absolute top-1/2 right-3 max-w-14 -translate-y-1/2 truncate text-sm text-muted-foreground">{unit}</span>}
    </div>
  )
}

// KPI em texto, de antes das métricas: continua editável e vale como requisito.
function LegacyKpi({ card, need }: { card: Card; need: boolean }) {
  const { t } = useProject().i18n
  return (
    <div className="grid gap-1 pt-1">
      <Label htmlFor="f-kpi" className={cn('text-xs font-normal text-muted-foreground', need && 'text-danger-2')}>{t('outcome.legacy')}</Label>
      <SaveOnBlur id="f-kpi" card={card} field="kpi" value={card.kpi} hint={t('card.fields.kpiHint')} disabled={!card.canEdit} need={need} />
      {card.kpi && <p className="text-xs text-muted-foreground">{t('outcome.legacyHint')}</p>}
    </div>
  )
}

// Escolher uma métrica das Metas (lista carregada quando o popover abre).
function MetricPicker({ card, need, onLegacy }: { card: Card; need: boolean; onLegacy?: () => void }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const [open, setOpen] = useState(false)
  const [list, setList] = useState<Choice[] | null>(null)
  const [q, setQ] = useState('')
  useEffect(() => {
    if (!open || list) return
    const ctrl = new AbortController()
    fetch('/metas/metricas', { headers: { Accept: 'application/json' }, signal: ctrl.signal })
      .then((r) => (r.ok ? r.json() : []))
      .then((data: Choice[]) => setList(Array.isArray(data) ? data : []))
      .catch(() => setList([]))
    return () => ctrl.abort()
  }, [open, list])
  const taken = new Set(card.metrics.map((m) => m.id))
  const term = q.trim().toLowerCase()
  const shown = (list ?? []).filter((m) => !taken.has(m.id) && (!term || `${m.name} ${m.objective ?? ''}`.toLowerCase().includes(term)))
  const pick = (m: Choice) => send('post', '/metas/iniciativas', { card_id: card.id, metric_id: m.id }, { via: ctx.via, onSuccess: () => setOpen(false) })
  return (
    <Popover open={open} onOpenChange={setOpen}>
      <PopoverTrigger asChild>
        <Button variant={card.metrics.length ? 'ghost' : 'outline'} size="sm" className={cn('justify-self-start', card.metrics.length > 0 && 'text-muted-foreground', need && 'border-dashed border-danger-2 text-danger-2')}>
          <Plus /> {t('outcome.pick')}
        </Button>
      </PopoverTrigger>
      <PopoverContent align="start" className="w-80 gap-1.5 p-1.5">
        <div className="relative">
          <Search className="pointer-events-none absolute top-1/2 left-2.5 size-3.5 -translate-y-1/2 text-muted-foreground" aria-hidden="true" />
          <Input autoFocus value={q} onChange={(e) => setQ(e.target.value)} placeholder={t('outcome.search')} aria-label={t('outcome.search')} className="h-9 bg-paper-3 pl-8" />
        </div>
        {list === null ? (
          <p className="px-2 py-2 text-sm text-muted-foreground">{t('common.loading')}</p>
        ) : (
          <ul role="listbox" aria-label={t('outcome.metric')} className="grid max-h-64 gap-0.5 overflow-y-auto">
            {shown.map((m) => (
              <li key={m.id}>
                <button type="button" role="option" aria-selected={false} onClick={() => pick(m)} className="grid w-full rounded-md px-2 py-1.5 text-left hover:bg-paper-2">
                  <span className="truncate text-sm">{m.name}{m.unit && <span className="text-muted-foreground"> · {m.unit}</span>}</span>
                  {m.objective && <span className="truncate text-xs text-muted-foreground">{m.objective}</span>}
                </button>
              </li>
            ))}
            {!shown.length && <li className="px-2 py-2 text-sm text-muted-foreground">{list.length ? t('outcome.noMatch') : t('outcome.none')}</li>}
          </ul>
        )}
        {onLegacy && (
          <button type="button" className="border-t px-2 pt-2 pb-1 text-left text-xs text-muted-foreground hover:text-ink" onClick={() => { onLegacy(); setOpen(false) }}>
            {t('outcome.legacy')}
          </button>
        )}
      </PopoverContent>
    </Popover>
  )
}
