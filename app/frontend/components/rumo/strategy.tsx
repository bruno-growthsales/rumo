import { useEffect, useState, type ReactNode } from 'react'
import { usePage } from '@inertiajs/react'
import { Check, Pencil, Sparkles, Trash2, X } from 'lucide-react'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { send } from '@/lib/actions'
import { useI18n, type I18n, type Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'
import type { MetricPanel, MetricStats, ObjectiveStatus, StrategyLogEntry } from '@/types'

type Method = 'post' | 'patch' | 'delete'

// Toda ação das metas vai com a origem "strategy" para o histórico.
export const go = (method: Method, url: string, data: Record<string, unknown> = {}, onSuccess?: () => void) => send(method, url, data, { via: 'strategy', onSuccess })

// "Hoje" no fuso do Rumo (Brasília), o mesmo do servidor. Com o relógio do navegador, depois
// das 21h (ou fora do Brasil) a data virava o dia seguinte e a leitura era recusada como futura.
export const todayIso = () => new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Sao_Paulo' }).format(new Date())

// Números no formato do idioma; a unidade vem como foi digitada ("%" cola no número).
export function useNum() {
  const { locale } = useI18n()
  const f = new Intl.NumberFormat(locale, { maximumFractionDigits: 2 })
  const num = (v: number | null | undefined, unit?: string | null) => {
    if (v === null || v === undefined) return ''
    const n = f.format(v)
    if (!unit) return n
    return unit === '%' ? `${n}%` : `${n} ${unit}`
  }
  const signed = (v: number, unit?: string | null) => (v > 0 ? `+${num(v, unit)}` : num(v, unit))
  return { num, signed }
}

// Data com ano: metas costumam passar do ano corrente ("31 dez 2027").
export const fmtYear = ({ fmt }: I18n, iso?: string | null) => (iso ? `${fmt(iso)} ${iso.slice(0, 4)}` : '')

const STATUS_TONE: Record<ObjectiveStatus, string> = {
  on_track: 'bg-ok-50 text-ok-fg',
  at_risk: 'bg-warn-50 text-warn-fg',
  off_track: 'bg-danger-50 text-danger-2',
  done: 'bg-brand-50 text-brand',
}

export function StatusBadge({ status }: { status: ObjectiveStatus }) {
  const { t } = useI18n()
  return <span className={cn('inline-flex h-6 items-center rounded-full px-2.5 text-xs font-medium whitespace-nowrap', STATUS_TONE[status])}>{t(`strategy.status.${status}` as Key)}</span>
}

export function ProgressBar({ value, label, className }: { value: number | null; label: string; className?: string }) {
  const pct = Math.round((value ?? 0) * 100)
  return (
    <span className={cn('relative inline-block h-1.5 w-full overflow-hidden rounded-full bg-paper-4', className)} role="progressbar" aria-label={label} aria-valuenow={pct} aria-valuemin={0} aria-valuemax={100}>
      <span className="absolute inset-y-0 left-0 rounded-full bg-brand" style={{ width: `${pct}%` }} />
    </span>
  )
}

export function ProposedBadge() {
  const { t } = useI18n()
  return (
    <span className="inline-flex h-6 items-center gap-1 rounded-full border border-dashed border-brand px-2 text-xs font-medium text-brand">
      <Sparkles className="size-3" aria-hidden="true" /> {t('strategy.proposal.badge')}
    </span>
  )
}

// Aceitar ou descartar um item proposto pela IA.
export function ProposalButtons({ kind, id }: { kind: 'objective' | 'metric' | 'link'; id: number }) {
  const { t } = useI18n()
  return (
    <span className="inline-flex items-center gap-1">
      <Button size="sm" variant="outline" className="h-7" onClick={() => go('post', '/metas/propostas/aceitar', { kind, id })}>
        <Check aria-hidden="true" /> {t('strategy.proposal.accept')}
      </Button>
      <Button size="sm" variant="ghost" className="h-7" onClick={() => go('post', '/metas/propostas/descartar', { kind, id })}>
        <X aria-hidden="true" /> {t('strategy.proposal.discard')}
      </Button>
    </span>
  )
}

// Remoção em dois cliques, como no editor de soluções.
export function ConfirmButton({ label, confirm, onConfirm, className, showLabel = false }: { label: string; confirm: string; onConfirm: () => void; className?: string; showLabel?: boolean }) {
  const [armed, setArmed] = useState(false)
  useEffect(() => {
    if (!armed) return
    const id = setTimeout(() => setArmed(false), 4000)
    return () => clearTimeout(id)
  }, [armed])
  return (
    <Button type="button" variant="ghost" size="sm" className={cn('h-7 text-muted-foreground', armed && 'text-danger-2', className)} onClick={() => (armed ? onConfirm() : setArmed(true))} aria-label={armed ? confirm : label}>
      <Trash2 aria-hidden="true" /> <span className={cn(!armed && !showLabel && 'sr-only')}>{armed ? confirm : label}</span>
    </Button>
  )
}

// Texto que vira campo ao clicar (Enter salva, Esc desiste). Sem permissão, só texto.
export function InlineText({ value, label, onSave, editable, className, children }: { value: string; label: string; onSave: (v: string) => void; editable: boolean; className?: string; children?: ReactNode }) {
  const [editing, setEditing] = useState(false)
  const [draft, setDraft] = useState(value)
  useEffect(() => setDraft(value), [value])
  if (!editable) return <span className={className}>{children ?? value}</span>
  if (!editing)
    return (
      <button type="button" className={cn('group inline-flex min-w-0 items-center gap-1.5 rounded-md text-left hover:bg-paper-2', className)} onClick={() => setEditing(true)} aria-label={label}>
        <span className="min-w-0">{children ?? value}</span>
        <Pencil className="size-3.5 shrink-0 text-muted-foreground opacity-0 group-hover:opacity-100" aria-hidden="true" />
      </button>
    )
  const save = () => {
    setEditing(false)
    if (draft.trim() && draft.trim() !== value) onSave(draft.trim())
    else setDraft(value)
  }
  return (
    <Input
      autoFocus
      aria-label={label}
      value={draft}
      className={cn('h-auto py-0.5', className)}
      onChange={(e) => setDraft(e.target.value)}
      onBlur={save}
      onKeyDown={(e) => {
        if (e.key === 'Enter') save()
        if (e.key === 'Escape') {
          setDraft(value)
          setEditing(false)
        }
      }}
    />
  )
}

// Mensagens de validação que o servidor devolveu (back_with_errors).
export function FormErrors() {
  const errors: Record<string, unknown> = usePage().props.errors ?? {}
  const list = Object.values(errors).flat().filter((v): v is string => typeof v === 'string')
  if (!list.length) return null
  return (
    <p role="alert" className="text-xs text-danger-2">
      {list.join(' · ')}
    </p>
  )
}

// Resumo de uma métrica: agora, alvo, falta, ritmo e projeção.
export function MetricNumbers({ m, compact = false }: { m: MetricStats; compact?: boolean }) {
  const i18n = useI18n()
  const { t } = i18n
  const { num, signed } = useNum()
  const pace = (v: number | null) => (v === null ? null : t('strategy.metric.perWeek', { value: signed(v, m.unit) }))
  const projection = m.reached
    ? t('strategy.metric.reached')
    : m.projection
      ? fmtYear(i18n, m.projection)
      : m.currentPace === null
        ? t('strategy.metric.fewReadings')
        : t('strategy.metric.never')
  const late = !m.reached && !!m.dueOn && !m.onPace && m.currentPace !== null
  const items: [string, ReactNode, boolean?][] = [
    [t('strategy.metric.remaining'), m.reached ? t('strategy.metric.reached') : num(m.remaining, m.unit)],
    [t('strategy.metric.needPace'), m.reached ? '—' : (pace(m.requiredPace) ?? t('strategy.metric.noDue'))],
    [t('strategy.metric.currentPace'), pace(m.currentPace) ?? t('strategy.metric.fewReadings')],
    [t('strategy.metric.projection'), projection, late],
  ]
  return (
    <dl className={cn('grid gap-x-6 gap-y-2', compact ? 'grid-cols-2 text-xs sm:grid-cols-4' : 'grid-cols-2 text-sm md:grid-cols-4')}>
      {items.map(([label, value, danger]) => (
        <div key={label} className="min-w-0">
          <dt className="text-xs text-ink-3">{label}</dt>
          <dd className={cn('font-medium tabular-nums', danger && 'text-danger-2')}>{value}</dd>
        </div>
      ))}
    </dl>
  )
}

// Gráfico simples da série: leituras, linha do alvo e o caminho ideal até ele.
export function MetricChart({ m }: { m: MetricPanel }) {
  const i18n = useI18n()
  const { t } = i18n
  const { num } = useNum()
  const points = m.series.map((p) => ({ x: Date.parse(p.date), y: p.value }))
  if (!points.length) return <p className="text-sm text-muted-foreground">{t('strategy.metric.noReadings')}</p>
  const start = m.startOn ? Date.parse(m.startOn) : null
  const due = m.dueOn ? Date.parse(m.dueOn) : null
  const xs = [...points.map((p) => p.x), ...(start ? [start] : []), ...(due ? [due] : [])]
  const ys = [...points.map((p) => p.y), m.targetValue, m.startValue]
  const [x0, x1] = [Math.min(...xs), Math.max(...xs)]
  const [lo, hi] = [Math.min(...ys), Math.max(...ys)]
  const pad = (hi - lo || 1) * 0.1
  const W = 600
  const H = 160
  const L = 8
  const R = 8
  const sx = (x: number) => L + ((x - x0) / (x1 - x0 || 1)) * (W - L - R)
  const sy = (y: number) => H - 16 - ((y - (lo - pad)) / (hi - lo + 2 * pad)) * (H - 32)
  const line = points.map((p) => `${sx(p.x).toFixed(1)},${sy(p.y).toFixed(1)}`).join(' ')
  const first = m.series[0]
  const last = m.series[m.series.length - 1]
  const label = t('strategy.metric.chart', { name: m.name, first: `${num(first.value, m.unit)} (${fmtYear(i18n, first.date)})`, last: `${num(last.value, m.unit)} (${fmtYear(i18n, last.date)})` })
  return (
    <figure className="grid gap-1">
      <svg viewBox={`0 0 ${W} ${H}`} className="h-40 w-full text-ink" role="img" aria-label={label} preserveAspectRatio="none">
        <line x1={L} x2={W - R} y1={sy(m.targetValue)} y2={sy(m.targetValue)} className="stroke-ink-4" strokeDasharray="4 4" vectorEffect="non-scaling-stroke" />
        {start !== null && due !== null && (
          <line x1={sx(start)} y1={sy(m.startValue)} x2={sx(due)} y2={sy(m.targetValue)} className="stroke-brand-100" strokeWidth={2} vectorEffect="non-scaling-stroke">
            <title>{t('strategy.metric.ideal')}</title>
          </line>
        )}
        <polyline points={line} fill="none" className="stroke-brand" strokeWidth={2} vectorEffect="non-scaling-stroke" />
        {points.map((p) => (
          <circle key={p.x} cx={sx(p.x)} cy={sy(p.y)} r={3} className="fill-brand" />
        ))}
      </svg>
      <figcaption className="flex justify-between text-xs text-ink-3">
        <span>{fmtYear(i18n, new Date(x0).toISOString().slice(0, 10))}</span>
        <span>
          {t('strategy.metric.target')}: {num(m.targetValue, m.unit)}
        </span>
        <span>{fmtYear(i18n, new Date(x1).toISOString().slice(0, 10))}</span>
      </figcaption>
    </figure>
  )
}

// Texto de um registro do histórico das metas, no idioma de quem lê.
export function strategyLogText(i18n: I18n, e: StrategyLogEntry) {
  const { t, dates } = i18n
  const key = `strategy.log.${e.what}` as Key
  const label = t(key)
  const value = (v: string | null) => {
    if (!v) return ''
    if (e.what.endsWith('field.status')) return t(`strategy.status.${v}` as Key)
    if (e.what.endsWith('field.direction')) return t(`strategy.metric.${v}` as Key)
    if (e.what === 'reading.recorded') {
      const [n, date] = v.split('@')
      return `${n} (${dates(date)})`
    }
    return dates(v)
  }
  return { label: label === key ? e.what : label, from: value(e.from), to: value(e.to) }
}
