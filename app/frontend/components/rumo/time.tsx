import { useEffect, useState, type FormEvent, type ReactNode } from 'react'
import { usePage } from '@inertiajs/react'
import { ArrowLeft, ChevronRight, Clock3, ListChecks, Pause, Pencil, Play, Plus, Target, Trash2 } from 'lucide-react'
import type { Card, TimeEntry } from '@/types'
import { api, send } from '@/lib/actions'
import { hm, minutesOf, parseDuration } from '@/lib/duration'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover'
import { chipClass, PopTitle, type ChipSize } from './chip'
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

export const clock = (s: number) => [Math.floor(s / 3600), Math.floor((s % 3600) / 60), s % 60].map((n, i) => (i ? String(n).padStart(2, '0') : String(n))).join(':')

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

// Minutos lançados nos filhos, netos etc. (o pai mostra a soma quando houver).
export function useTreeMinutes(card: Card) {
  const ctx = useProject()
  let total = 0
  let level = [card.id]
  const seen = new Set(level)
  while (level.length) {
    const kids = ctx.project.cards.filter((x) => x.parentId !== null && level.includes(x.parentId) && !seen.has(x.id))
    kids.forEach((k) => {
      seen.add(k.id)
      total += minutesOf(k.trackedHours)
    })
    level = kids.map((k) => k.id)
  }
  return total
}

type View = 'menu' | 'log' | 'estimate' | 'entries'

// Tempo do card num chip só: ▶/■ do cronômetro e "1h20 / 4h" (rodando, conta ao vivo).
// O texto abre o menu: lançar tempo, estimativa e os lançamentos (editar/apagar os seus).
// entries: os lançamentos do card (só no painel; nas linhas de subtarefa fica sem a lista).
export function TimeChip({ card, entries, size = 'md' }: { card: Card; entries?: TimeEntry[]; size?: ChipSize }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const timer = useTimer()
  const here = timer?.cardId === card.id
  const elapsed = useElapsed(here ? timer?.startedAt : null)
  const kids = useTreeMinutes(card)
  const [open, setOpen] = useState(false)
  const [view, setView] = useState<View>('menu')
  useEffect(() => {
    if (!open) setView('menu')
  }, [open])
  const canTrack = ctx.scopeOf(card).permission.canCreate && card.stage !== 5
  const canEstimate = card.canEdit && card.stage !== 5
  const own = minutesOf(card.trackedHours) + Math.floor(elapsed / 60)
  const total = own + kids
  const estimate = card.estimateHours != null ? minutesOf(card.estimateHours) : null
  if (!canTrack && !canEstimate && !total && estimate == null) return null
  const text = estimate != null ? t('chips.time.of', { tracked: hm(total), estimate: hm(estimate) }) : total ? hm(total) : t('chips.time.none')
  const over = estimate != null && estimate > 0 && total > estimate
  const tone = here ? 'brand' : over ? 'warn' : total || estimate != null ? 'plain' : 'empty'
  const name = t('chips.time.label', { title: card.title })
  const sm = size === 'sm'
  const stopStart = here ? t('time.stop', { title: card.title }) : t('time.start', { title: card.title })
  return (
    <span className={cn(chipClass(tone, size), 'gap-0 p-0')} data-testid="time-chip">
      {canTrack && (
        <button
          type="button"
          className={cn('inline-flex h-full items-center justify-center rounded-l-full outline-none hover:bg-ink/5 focus-visible:ring-[3px] focus-visible:ring-ring/50', sm ? 'w-6 pl-0.5' : 'w-8 pl-1')}
          aria-pressed={here}
          aria-label={stopStart}
          title={stopStart}
          onClick={() => (here ? timerApi.stop(ctx.via) : timerApi.start(card.id, ctx.via))}
        >
          {here ? <Pause aria-hidden="true" /> : <Play aria-hidden="true" />}
        </button>
      )}
      <Popover open={open} onOpenChange={setOpen}>
        <PopoverTrigger asChild>
          <button
            type="button"
            aria-label={`${name}: ${text}`}
            className={cn('inline-flex h-full items-center gap-1.5 rounded-r-full outline-none hover:bg-ink/5 focus-visible:ring-[3px] focus-visible:ring-ring/50', canTrack ? (sm ? 'pr-2 pl-0.5' : 'pr-3 pl-1') : cn('rounded-l-full', sm ? 'px-2' : 'px-3'))}
          >
            {!canTrack && <Clock3 aria-hidden="true" />}
            {here && <span className="font-medium">{clock(elapsed)}</span>}
            {here && <span className="opacity-50" aria-hidden="true">·</span>}
            <span>{text}</span>
          </button>
        </PopoverTrigger>
        <PopoverContent align="start" className="w-80 gap-2 p-2">
          {view === 'menu' && (
            <>
              <PopTitle aside={kids > 0 && <span className="text-xs text-muted-foreground tabular-nums">{t('chips.time.withKids', { total: hm(total) })}</span>}>
                {hm(own)}{estimate != null && <span className="font-normal text-muted-foreground"> / {hm(estimate)}</span>}
              </PopTitle>
              <ul className="grid">
                {canTrack && <MenuItem icon={<Plus />} label={t('chips.time.log')} onClick={() => setView('log')} />}
                {canEstimate && <MenuItem icon={<Target />} label={t('chips.time.estimate')} hint={estimate != null ? hm(estimate) : undefined} onClick={() => setView('estimate')} />}
                {entries && <MenuItem icon={<ListChecks />} label={t('chips.time.entries')} hint={entries.length ? String(entries.length) : undefined} onClick={() => setView('entries')} />}
              </ul>
            </>
          )}
          {view !== 'menu' && (
            <Button type="button" variant="ghost" size="sm" className="-ml-1 justify-self-start text-muted-foreground" onClick={() => setView('menu')}>
              <ArrowLeft /> {t('chips.time.back')}
            </Button>
          )}
          {view === 'log' && <LogForm card={card} onDone={() => setOpen(false)} />}
          {view === 'estimate' && <EstimateForm card={card} onDone={() => setOpen(false)} />}
          {view === 'entries' && <Entries entries={entries ?? []} />}
        </PopoverContent>
      </Popover>
    </span>
  )
}

function MenuItem({ icon, label, hint, onClick }: { icon: ReactNode; label: string; hint?: string; onClick: () => void }) {
  return (
    <li>
      <button type="button" onClick={onClick} className="flex min-h-9 w-full items-center gap-2.5 rounded-md px-2 text-left text-sm hover:bg-paper-2 [&_svg]:size-4 [&_svg]:text-muted-foreground">
        {icon}
        <span className="flex-1">{label}</span>
        {hint && <span className="text-xs text-muted-foreground tabular-nums">{hint}</span>}
        <ChevronRight aria-hidden="true" />
      </button>
    </li>
  )
}

// Campo de tempo com leitura ao vivo: "1h30" mostra "Leu como 1h30"; o que não dá pra ler avisa.
function DurationInput({ id, label, value, onChange, autoFocus }: { id: string; label: string; value: string; onChange: (v: string) => void; autoFocus?: boolean }) {
  const { t } = useProject().i18n
  const minutes = value.trim() ? parseDuration(value) : null
  const bad = !!value.trim() && minutes === null
  return (
    <div className="grid gap-1">
      <Label htmlFor={id} className="text-xs">{label}</Label>
      <Input id={id} autoFocus={autoFocus} value={value} onChange={(e) => onChange(e.target.value)} placeholder={t('chips.time.amountHint')} aria-invalid={bad || undefined} aria-describedby={`${id}-read`} className="h-9 bg-paper-3 tabular-nums" autoComplete="off" />
      <p id={`${id}-read`} className={cn('min-h-4 text-xs', bad ? 'text-danger-2' : 'text-muted-foreground')} aria-live="polite">
        {bad ? t('chips.time.invalid') : minutes !== null ? t('chips.time.read', { value: hm(minutes) }) : ''}
      </p>
    </div>
  )
}

function LogForm({ card, onDone }: { card: Card; onDone: () => void }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const [amount, setAmount] = useState('')
  const [day, setDay] = useState(ctx.today)
  const [note, setNote] = useState('')
  const [error, setError] = useState<string | null>(null)
  const minutes = parseDuration(amount)
  const submit = (e: FormEvent) => {
    e.preventDefault()
    if (!minutes) return
    setError(null)
    send('post', `/cards/${card.id}/time_entries`, { duration: amount.trim(), day, note }, { via: ctx.via, onSuccess: onDone, onError: (errs) => setError(Object.values(errs)[0] ?? null) })
  }
  return (
    <form className="grid gap-2" onSubmit={submit}>
      <PopTitle>{t('chips.time.log')}</PopTitle>
      <div className="grid grid-cols-[1fr_9rem] gap-2">
        <DurationInput id={`log-${card.id}`} label={t('chips.time.amount')} value={amount} onChange={setAmount} autoFocus />
        <div className="grid content-start gap-1">
          <Label htmlFor={`day-${card.id}`} className="text-xs">{t('chips.time.day')}</Label>
          <Input id={`day-${card.id}`} type="date" required max={ctx.today} value={day} onChange={(e) => setDay(e.target.value)} className="h-9 bg-paper-3" />
        </div>
      </div>
      <Input value={note} maxLength={500} onChange={(e) => setNote(e.target.value)} placeholder={t('chips.time.note')} aria-label={t('chips.time.note')} className="h-9 bg-paper-3" />
      {error && <p className="text-xs text-danger-2" role="alert">{error}</p>}
      <Button type="submit" size="sm" disabled={!minutes} className="justify-self-end">{t('chips.time.save')}</Button>
    </form>
  )
}

function EstimateForm({ card, onDone }: { card: Card; onDone: () => void }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const [value, setValue] = useState(card.estimateHours != null ? hm(minutesOf(card.estimateHours)) : '')
  const [error, setError] = useState<string | null>(null)
  const minutes = parseDuration(value)
  const save = (raw: string) => {
    setError(null)
    api.updateCard(card.id, { estimate_hours: raw }, ctx.via)
    onDone()
  }
  return (
    <form
      className="grid gap-2"
      onSubmit={(e) => {
        e.preventDefault()
        if (minutes === null) return setError(t('chips.time.invalid'))
        save(value.trim())
      }}
    >
      <PopTitle>{t('chips.time.estimate')}</PopTitle>
      <DurationInput id={`estimate-${card.id}`} label={t('chips.time.estimateLabel')} value={value} onChange={setValue} autoFocus />
      {error && <p className="text-xs text-danger-2" role="alert">{error}</p>}
      <div className="flex justify-end gap-1">
        {card.estimateHours != null && <Button type="button" variant="ghost" size="sm" onClick={() => save('')}>{t('chips.time.clearEstimate')}</Button>}
        <Button type="submit" size="sm" disabled={minutes === null}>{t('chips.time.saveEstimate')}</Button>
      </div>
    </form>
  )
}

const localDay = (iso: string) => {
  const d = new Date(iso)
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`
}

// Lançamentos do card, do mais novo ao mais antigo; quem lançou edita (tempo e nota) e apaga.
function Entries({ entries }: { entries: TimeEntry[] }) {
  const ctx = useProject()
  const { t, fmt } = ctx.i18n
  const [editing, setEditing] = useState<number | null>(null)
  const [amount, setAmount] = useState('')
  const [note, setNote] = useState('')
  if (!entries.length) return <p className="px-1 py-2 text-sm text-muted-foreground">{t('chips.time.empty')}</p>
  const list = [...entries].sort((a, b) => b.startedAt.localeCompare(a.startedAt))
  return (
    <ul className="-mx-1 grid max-h-72 divide-y overflow-y-auto">
      {list.map((e) => {
        const mine = e.userId === ctx.meId && !!e.endedAt
        const who = ctx.members.get(e.userId)?.name ?? '?'
        if (editing === e.id)
          return (
            <li key={e.id} className="px-1 py-2">
              <form
                className="grid gap-2"
                onSubmit={(ev) => {
                  ev.preventDefault()
                  if (!parseDuration(amount)) return
                  timerApi.update(e.id, { duration: amount.trim(), note }, ctx.via, () => setEditing(null))
                }}
              >
                <DurationInput id={`entry-${e.id}`} label={t('chips.time.amount')} value={amount} onChange={setAmount} autoFocus />
                <Input value={note} maxLength={500} onChange={(ev) => setNote(ev.target.value)} placeholder={t('chips.time.note')} aria-label={t('chips.time.note')} className="h-8 bg-paper-3" />
                <div className="flex justify-end gap-1">
                  <Button type="button" variant="ghost" size="sm" onClick={() => setEditing(null)}>{t('common.cancel')}</Button>
                  <Button type="submit" size="sm" disabled={!parseDuration(amount)}>{t('chips.time.update')}</Button>
                </div>
              </form>
            </li>
          )
        return (
          <li key={e.id} className="flex items-center gap-2 px-1 py-1.5 text-xs">
            <span className="w-14 shrink-0 text-sm font-medium tabular-nums text-ink">{e.endedAt ? hm(e.seconds / 60) : '…'}</span>
            <span className="min-w-0 flex-1">
              <span className="block truncate text-ink-3">{[who, fmt(localDay(e.startedAt))].join(' · ')}</span>
              {(e.note || e.source === 'timer') && <span className="block truncate text-muted-foreground">{[e.note, e.source === 'timer' ? t('time.sources.timer') : null].filter(Boolean).join(' · ')}</span>}
            </span>
            {mine && (
              <>
                <Button type="button" variant="ghost" size="icon-xs" aria-label={t('time.edit')} onClick={() => { setEditing(e.id); setAmount(hm(e.seconds / 60)); setNote(e.note ?? '') }}><Pencil /></Button>
                <Button type="button" variant="ghost" size="icon-xs" aria-label={t('time.remove')} onClick={() => timerApi.remove(e.id, ctx.via)}><Trash2 /></Button>
              </>
            )}
          </li>
        )
      })}
    </ul>
  )
}
