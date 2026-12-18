import { useState } from 'react'
import type { DateRange as DayRange } from 'react-day-picker'
import { enUS, es, ptBR } from 'react-day-picker/locale'
import { Calendar } from '@/components/ui/calendar'
import { Button } from '@/components/ui/button'
import type { ReactNode } from 'react'
import { ArrowRight, CalendarDays } from 'lucide-react'
import { Link } from '@inertiajs/react'
import type { Color } from '@/types'
import { COLORS } from '@/lib/rumo'
import { useI18n } from '@/lib/i18n'
import { cn } from '@/lib/utils'
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover'

export function Pill({ color, children, className }: { color: Color; children: ReactNode; className?: string }) {
  return (
    <span className={cn('inline-flex h-6 items-center rounded-full px-2 text-xs font-medium whitespace-nowrap', className)} style={{ background: COLORS[color].bg, color: COLORS[color].fg }}>
      {children}
    </span>
  )
}

export function Bar({ value, total, late, className }: { value: number; total: number; late?: boolean; className?: string }) {
  const { t } = useI18n()
  const pct = total ? Math.round((value / total) * 100) : 0
  return (
    <span className={cn('relative inline-block h-1.5 w-16 overflow-hidden rounded-full bg-paper-4', className)} role="img" aria-label={t('n.steps', { done: value, count: total })}>
      <span className={cn('absolute inset-y-0 left-0 rounded-full', late ? 'bg-danger' : 'bg-ink')} style={{ width: `${pct}%` }} />
    </span>
  )
}

type DatesProps = {
  start?: string | null
  end?: string | null
  onChange?: (start: string | null, end: string | null) => void
  name?: string
  late?: boolean
  need?: boolean
  single?: boolean
  pill?: boolean
}

const LOCALES = { 'pt-BR': ptBR, en: enUS, es } as const
// Data ISO (AAAA-MM-DD) <-> Date local, sem fuso deslocar o dia.
const toDate = (iso?: string | null) => (iso ? new Date(`${iso}T12:00:00`) : undefined)
const toIso = (d?: Date) => (d ? `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}` : null)

// Período compacto ("3 a 9 dez") que abre um calendário. Só salva quando o
// período fecha (dois cliques) ou na data única.
export function DateRange({ start, end, onChange, name, late, need, single, pill }: DatesProps) {
  const { t, range, locale } = useI18n()
  const [open, setOpen] = useState(false)
  const [draft, setDraft] = useState<DayRange | undefined>()
  name = name ?? t('common.dates')
  const text = range(start, end) || t('common.dates')
  const tone = late ? 'bg-danger-100 text-danger-2' : need && !end ? 'text-danger-2 border-dashed border-danger-2' : end ? 'text-ink' : 'text-muted-foreground'
  const chip = (
    <span className={cn('inline-flex h-7 items-center gap-1 rounded-md border border-transparent px-1.5 text-xs whitespace-nowrap', tone, onChange && 'hover:border-line-3', pill && 'h-8 gap-1.5 rounded-full px-3 text-sm', pill && !late && end && 'border-line-3', pill && !end && !need && 'border-dashed border-line-3')}>
      <CalendarDays className="size-3.5" aria-hidden="true" />
      {text}
    </span>
  )
  if (!onChange) return <span aria-label={`${name}: ${text}`}>{chip}</span>
  const loc = LOCALES[locale as keyof typeof LOCALES] ?? ptBR
  const current = draft ?? { from: toDate(single ? end : start), to: toDate(end) }
  const pick = (r: DayRange | undefined) => {
    setDraft(r)
    if (r?.from && r.to) {
      onChange(toIso(r.from), toIso(r.to))
      setDraft(undefined)
      setOpen(false)
    }
  }
  return (
    <Popover open={open} onOpenChange={(o) => { setOpen(o); if (!o) setDraft(undefined) }}>
      <PopoverTrigger asChild>
        <button type="button" aria-label={`${name}: ${range(start, end) || t('measure.define')}`}>{chip}</button>
      </PopoverTrigger>
      <PopoverContent className="w-auto p-0" align="start">
        <div className="flex items-center justify-between gap-4 border-b px-3 py-2 text-xs">
          <span className="font-medium">{name}</span>
          <span className="text-muted-foreground">
            {single ? range(null, end) || t('measure.define') : draft?.from && !draft.to ? t('common.pickEnd') : range(start, end) || t('common.pickStart')}
          </span>
        </div>
        {single ? (
          <Calendar
            mode="single"
            locale={loc}
            selected={toDate(end)}
            defaultMonth={toDate(end)}
            onSelect={(d) => { onChange(start ?? null, toIso(d)); setOpen(false) }}
          />
        ) : (
          <Calendar mode="range" resetOnSelect locale={loc} selected={current} defaultMonth={current.from} onSelect={pick} />
        )}
        {(start || end) && (
          <div className="flex justify-end border-t px-3 py-2">
            <Button variant="ghost" size="sm" onClick={() => { onChange(null, null); setOpen(false) }}>
              {t('common.clear')}
            </Button>
          </div>
        )}
      </PopoverContent>
    </Popover>
  )
}

// Estado vazio: o que falta, de onde isso vem (hint) e um atalho para a tela que resolve.
export function Empty({ children, hint, action }: { children: ReactNode; hint?: ReactNode; action?: { label: string; href: string } }) {
  return (
    <div className="grid justify-items-center gap-1.5 rounded-xl border border-dashed border-line-3 px-6 py-10 text-center">
      <p className="text-sm font-medium text-ink-2">{children}</p>
      {hint && <p className="max-w-md text-sm text-ink-4">{hint}</p>}
      {action && (
        <Button asChild variant="outline" size="sm" className="mt-2 h-8">
          <Link href={action.href}>
            {action.label} <ArrowRight aria-hidden="true" />
          </Link>
        </Button>
      )}
    </div>
  )
}
