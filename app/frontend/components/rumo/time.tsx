import { useEffect, useState } from 'react'
import { usePage } from '@inertiajs/react'
import { Pause, Pencil, Play, Plus, Trash2 } from 'lucide-react'
import type { Card, TimeEntry } from '@/types'
import { send } from '@/lib/actions'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { useProject } from './context'

// Cronômetro opcional e horas lançadas. O tempo de cada etapa já vem do histórico (BI);
// isto é só para quem quer precisão nas horas.
export const timerApi = {
  start: (cardId: number, via: string) => send('post', `/cards/${cardId}/timer`, {}, { via }),
  stop: (via: string) => send('delete', '/timer', {}, { via }),
  create: (cardId: number, data: Record<string, unknown>, via: string, onSuccess?: () => void) => send('post', `/cards/${cardId}/time_entries`, data, { via, onSuccess }),
  update: (id: number, data: Record<string, unknown>, via: string, onSuccess?: () => void) => send('patch', `/time_entries/${id}`, data, { via, onSuccess }),
  remove: (id: number, via: string) => send('delete', `/time_entries/${id}`, {}, { via }),
}

// Horas com uma casa no idioma de quem lê ("1,5" ou "1.5").
export const hoursText = (locale: string, h: number) => new Intl.NumberFormat(locale, { maximumFractionDigits: 1 }).format(h)

const clock = (s: number) => [Math.floor(s / 3600), Math.floor((s % 3600) / 60), s % 60].map((n, i) => (i ? String(n).padStart(2, '0') : String(n))).join(':')

// Segundos desde o início, atualizando a cada segundo.
export function useElapsed(startedAt: string | null | undefined) {
  const [now, setNow] = useState(() => Date.now())
  useEffect(() => {
    if (!startedAt) return
    const id = window.setInterval(() => setNow(Date.now()), 1000)
    return () => window.clearInterval(id)
  }, [startedAt])
  return startedAt ? Math.max(0, Math.floor((now - Date.parse(startedAt)) / 1000)) : 0
}

export function useTimer() {
  return usePage().props.timer ?? null
}

// Play/stop discreto. Rodando neste card mostra o relógio; leitor não vê.
export function TimerButton({ card, className }: { card: Card; className?: string }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const timer = useTimer()
  const here = timer?.cardId === card.id
  const elapsed = useElapsed(here ? timer?.startedAt : null)
  if (!ctx.scopeOf(card).permission.canCreate || card.stage === 5) return null
  return (
    <Button
      type="button"
      variant="ghost"
      size="sm"
      className={cn('tabular-nums', here && 'text-brand', className)}
      aria-pressed={here}
      aria-label={here ? t('time.stop', { title: card.title }) : t('time.start', { title: card.title })}
      title={here ? t('time.stop', { title: card.title }) : t('time.start', { title: card.title })}
      onClick={() => (here ? timerApi.stop(ctx.via) : timerApi.start(card.id, ctx.via))}
    >
      {here ? <Pause /> : <Play />}
      {here && <span>{clock(elapsed)}</span>}
    </Button>
  )
}

// Cronômetro aberto em outro card (aparece no Fazer): nome do card, relógio e parar.
export function RunningTimer() {
  const ctx = useProject()
  const { t } = ctx.i18n
  const timer = useTimer()
  const elapsed = useElapsed(timer?.startedAt)
  if (!timer) return null
  return (
    <span role="status" className="inline-flex items-center gap-2 rounded-full border border-line-3 bg-paper-3 py-0.5 pr-1 pl-3 text-sm">
      <span className="size-2 rounded-full bg-brand" aria-hidden="true" />
      <button type="button" className="max-w-56 truncate hover:underline" onClick={() => ctx.openCard(timer.cardId)}>
        {t('time.on', { title: timer.cardTitle })}
      </button>
      <span className="tabular-nums text-ink-3">{clock(elapsed)}</span>
      <Button type="button" variant="ghost" size="icon-xs" aria-label={t('time.stop', { title: timer.cardTitle })} onClick={() => timerApi.stop(ctx.via)}>
        <Pause />
      </Button>
    </span>
  )
}

const pad = (n: number) => String(n).padStart(2, '0')
const localParts = (iso: string) => {
  const d = new Date(iso)
  return { date: `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`, time: `${pad(d.getHours())}:${pad(d.getMinutes())}` }
}

type Form = { id: number | null; date: string; from: string; to: string; note: string }

// Linha do card: cronômetro, horas lançadas x estimativa e o lançamento manual.
export function CardTime({ card, entries = [] }: { card: Card; entries?: TimeEntry[] }) {
  const ctx = useProject()
  const { t, locale, fmt } = ctx.i18n
  const [form, setForm] = useState<Form | null>(null)
  const [estimate, setEstimate] = useState(card.estimateHours == null ? '' : String(card.estimateHours))
  useEffect(() => setEstimate(card.estimateHours == null ? '' : String(card.estimateHours)), [card.estimateHours])
  const canTrack = ctx.scopeOf(card).permission.canCreate && card.stage !== 5
  const saveEstimate = () => {
    const value = estimate.trim().replace(',', '.')
    if (value === (card.estimateHours == null ? '' : String(card.estimateHours))) return
    send('patch', `/cards/${card.id}`, { estimate_hours: value }, { via: ctx.via })
  }
  const submit = () => {
    if (!form) return
    const data = { started_at: `${form.date}T${form.from}`, ended_at: `${form.date}T${form.to}`, note: form.note }
    const done = () => setForm(null)
    if (form.id) timerApi.update(form.id, data, ctx.via, done)
    else timerApi.create(card.id, data, ctx.via, done)
  }
  const edit = (e: TimeEntry) => {
    const a = localParts(e.startedAt)
    setForm({ id: e.id, date: a.date, from: a.time, to: e.endedAt ? localParts(e.endedAt).time : a.time, note: e.note ?? '' })
  }

  if (!canTrack && !card.trackedHours && card.estimateHours == null) return null
  return (
    <div className="grid gap-2 text-sm text-ink-3">
      <div className="flex flex-wrap items-center gap-x-3 gap-y-1">
        <TimerButton card={card} className="-ml-2.5" />
        <span className="tabular-nums">
          {t('time.tracked', { hours: hoursText(locale, card.trackedHours) })}
          {card.estimateHours != null && <> {t('time.ofEstimate', { hours: hoursText(locale, card.estimateHours) })}</>}
        </span>
        {card.canEdit && card.stage !== 5 && (
          <span className="inline-flex items-center gap-1.5">
            <Label htmlFor={`estimate-${card.id}`} className="font-normal text-ink-3">{t('time.estimate')}</Label>
            <Input
              id={`estimate-${card.id}`}
              inputMode="decimal"
              aria-label={t('time.estimateHours')}
              className="h-7 w-16 tabular-nums"
              value={estimate}
              onChange={(e) => setEstimate(e.target.value)}
              onBlur={saveEstimate}
              onKeyDown={(e) => e.key === 'Enter' && (e.currentTarget as HTMLInputElement).blur()}
            />
            h
          </span>
        )}
        {canTrack && !form && (
          <Button type="button" variant="ghost" size="sm" onClick={() => setForm({ id: null, date: ctx.today, from: '09:00', to: '10:00', note: '' })}>
            <Plus /> {t('time.log')}
          </Button>
        )}
      </div>
      {form && (
        <form
          className="grid grid-cols-2 items-end gap-2 rounded-lg border bg-paper-2 p-3 sm:grid-cols-[9rem_6rem_6rem_minmax(0,1fr)_auto]"
          onSubmit={(e) => {
            e.preventDefault()
            submit()
          }}
        >
          <Label className="grid gap-1 font-normal">{t('time.date')}<Input type="date" required value={form.date} onChange={(e) => setForm({ ...form, date: e.target.value })} /></Label>
          <Label className="grid gap-1 font-normal">{t('time.from')}<Input type="time" required value={form.from} onChange={(e) => setForm({ ...form, from: e.target.value })} /></Label>
          <Label className="grid gap-1 font-normal">{t('time.to')}<Input type="time" required value={form.to} onChange={(e) => setForm({ ...form, to: e.target.value })} /></Label>
          <Label className="grid gap-1 font-normal">{t('time.note')}<Input value={form.note} maxLength={500} onChange={(e) => setForm({ ...form, note: e.target.value })} /></Label>
          <span className="col-span-2 flex gap-1 sm:col-span-1">
            <Button type="submit" size="sm">{form.id ? t('time.update') : t('time.save')}</Button>
            <Button type="button" variant="ghost" size="sm" onClick={() => setForm(null)}>{t('common.cancel')}</Button>
          </span>
        </form>
      )}
      {entries.length > 0 && (
        <details className="group">
          <summary className="cursor-pointer text-xs hover:text-ink">{t('time.entries')} · {entries.length}</summary>
          <ul className="mt-1 divide-y">
            {entries.map((e) => {
              const mine = e.userId === ctx.meId
              const a = localParts(e.startedAt)
              const b = e.endedAt ? localParts(e.endedAt).time : '…'
              return (
                <li key={e.id} className="flex items-center gap-3 py-1.5 text-xs">
                  <span className="w-24 shrink-0 truncate">{ctx.members.get(e.userId)?.name ?? '?'}</span>
                  <span className="shrink-0 tabular-nums">{fmt(a.date)} {a.time}–{b}</span>
                  <span className="shrink-0 tabular-nums text-ink">{t('time.hours', { hours: hoursText(locale, e.seconds / 3600) })}</span>
                  <span className="min-w-0 flex-1 truncate">{[e.note, t(`time.sources.${e.source}`)].filter(Boolean).join(' · ')}</span>
                  {mine && e.endedAt && (
                    <>
                      <Button type="button" variant="ghost" size="icon-xs" aria-label={t('time.edit')} onClick={() => edit(e)}><Pencil /></Button>
                      <Button type="button" variant="ghost" size="icon-xs" aria-label={t('time.remove')} onClick={() => timerApi.remove(e.id, ctx.via)}><Trash2 /></Button>
                    </>
                  )}
                </li>
              )
            })}
          </ul>
        </details>
      )}
    </div>
  )
}
