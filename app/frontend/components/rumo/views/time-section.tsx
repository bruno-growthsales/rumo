import type { ReactNode } from 'react'
import { router, usePage } from '@inertiajs/react'
import type { Card, TimeReport, TimeRow } from '@/types'
import { cn } from '@/lib/utils'
import { Segmented } from '../segmented'
import { useProject } from '../context'
import { hoursText } from '../time'

type Days = '30' | '90' | '365'
type Bar = { key: string; label: ReactNode; value: number; text: string; strong?: boolean; onClick?: () => void }

const avg = (xs: number[]) => (xs.length ? xs.reduce((a, b) => a + b, 0) / xs.length : null)
const median = (xs: number[]) => {
  if (!xs.length) return null
  const s = [...xs].sort((a, b) => a - b)
  const m = Math.floor(s.length / 2)
  return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2
}

function Head({ title, note }: { title: string; note: ReactNode }) {
  return (
    <div className="mb-2 flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1 border-b pb-3">
      <h3 className="text-base font-semibold">{title}</h3>
      <span className="text-xs text-muted-foreground">{note}</span>
    </div>
  )
}

// Barras horizontais em SVG, com as cores dos tokens (tinta; destaque em anil).
function SvgBars({ rows, empty }: { rows: Bar[]; empty: string }) {
  const max = Math.max(0.0001, ...rows.map((r) => r.value))
  if (!rows.length) return <p className="py-3 text-sm text-muted-foreground">{empty}</p>
  return (
    <ul className="divide-y">
      {rows.map((r) => (
        <li key={r.key}>
          <button type="button" disabled={!r.onClick} onClick={r.onClick} className={cn('grid w-full grid-cols-[minmax(96px,1fr)_minmax(80px,1.4fr)_auto] items-center gap-4 py-2.5 text-left text-sm enabled:hover:bg-paper-2', r.strong && 'font-semibold')}>
            <span className="truncate">{r.label}</span>
            <svg viewBox="0 0 100 8" preserveAspectRatio="none" className="h-2 w-full" aria-hidden="true">
              <rect x="0" y="0" height="8" rx="4" width={Math.max(r.value ? 2 : 0, (r.value / max) * 100)} className={r.strong ? 'fill-brand' : 'fill-ink'} />
            </svg>
            <span className="text-right whitespace-nowrap tabular-nums">{r.text}</span>
          </button>
        </li>
      ))}
    </ul>
  )
}

// Estimado x real: duas barras por card (estimado em traço claro, lançado em tinta).
function EstimateChart({ items }: { items: { c: Card; est: number; real: number }[] }) {
  const ctx = useProject()
  const { t, locale } = ctx.i18n
  const max = Math.max(0.0001, ...items.flatMap((x) => [x.est, x.real]))
  return (
    <ul className="divide-y">
      {items.map(({ c, est, real }) => (
        <li key={c.id}>
          <button type="button" onClick={() => ctx.openCard(c.id)} className="grid w-full grid-cols-[minmax(96px,1fr)_minmax(80px,1.4fr)_auto] items-center gap-4 py-2.5 text-left text-sm hover:bg-paper-2">
            <span className="truncate">{c.title}</span>
            <svg viewBox="0 0 100 14" preserveAspectRatio="none" className="h-3.5 w-full" role="img" aria-label={`${t('time.estimated')} ${hoursText(locale, est)} h · ${t('time.real')} ${hoursText(locale, real)} h`}>
              <rect x="0" y="0" height="5" rx="2.5" width={(est / max) * 100} className="fill-ink-4" />
              <rect x="0" y="8" height="5" rx="2.5" width={Math.max(real ? 1 : 0, (real / max) * 100)} className="fill-ink" />
            </svg>
            <span className="text-right whitespace-nowrap tabular-nums">
              {hoursText(locale, real)} / {hoursText(locale, est)} h
            </span>
          </button>
        </li>
      ))}
    </ul>
  )
}

// Seção "Tempo" do BI: tudo tirado do histórico (TimeReport), somando só os cards da tela.
export function TimeSection({ cards }: { cards: Card[] }) {
  const ctx = useProject()
  const { t, locale } = ctx.i18n
  const report = usePage<{ timeReport?: TimeReport | null }>().props.timeReport
  if (!report) return null
  const byId = new Map(report.rows.map((r) => [r.id, r]))
  const list = cards.map((c) => ({ c, r: byId.get(c.id) })).filter((x): x is { c: Card; r: TimeRow } => !!x.r)
  const d = (n: number | null) => (n == null ? '–' : t('time.days', { days: hoursText(locale, n) }))

  // Etapas, lead e cycle: só os cards de cima (subtarefa é marcada direto, sem passar pelas etapas).
  const tops = list.filter(({ c }) => !c.parentId)
  const stageAvg = [0, 1, 2, 3].map((n) => avg(tops.map(({ r }) => r.stageDays[n]).filter((v) => v > 0)) ?? 0)
  const slowest = stageAvg.some((v) => v > 0) ? stageAvg.indexOf(Math.max(...stageAvg)) : -1
  const stageRows: Bar[] = stageAvg.map((v, n) => ({
    key: String(n),
    label: n === slowest ? <>{ctx.stage(n)} <span className="text-xs font-normal text-brand">· {t('time.bottleneck')}</span></> : ctx.stage(n),
    value: v,
    text: d(v),
    strong: n === slowest,
  }))

  const leads = tops.map(({ r }) => r.leadDays).filter((v): v is number => v != null)
  const cycles = tops.map(({ r }) => r.cycleDays).filter((v): v is number => v != null)
  const tiles = [
    { k: t('time.lead'), hint: t('time.leadHint'), xs: leads },
    { k: t('time.cycle'), hint: t('time.cycleHint'), xs: cycles },
  ]

  const stale = list.filter(({ c, r }) => c.stage < 4 && r.idleDays != null && r.idleDays >= report.staleDays).sort((a, b) => (b.r.idleDays ?? 0) - (a.r.idleDays ?? 0))

  const people = new Map<number, { exec: number; hours: number }>()
  list.forEach(({ r }) =>
    r.people.forEach((p) => {
      const x = people.get(p.id) ?? { exec: 0, hours: 0 }
      x.exec += p.execDays
      x.hours += p.trackedHours
      people.set(p.id, x)
    }),
  )
  const peopleRows: Bar[] = [...people.entries()]
    .sort((a, b) => b[1].exec - a[1].exec || b[1].hours - a[1].hours)
    .map(([id, x]) => ({
      key: String(id),
      label: ctx.members.get(id)?.name ?? '?',
      value: x.exec,
      text: [t('time.execDays', { days: hoursText(locale, x.exec) }), x.hours ? t('time.hours', { hours: hoursText(locale, x.hours) }) : null].filter(Boolean).join(' · '),
    }))

  const estimates = list
    .filter(({ c }) => c.estimateHours != null)
    .map(({ c, r }) => ({ c, est: c.estimateHours ?? 0, real: r.totalHours }))
    .sort((a, b) => Math.abs(b.real - b.est) - Math.abs(a.real - a.est))
    .slice(0, 10)

  const reload = (days: Days) => router.reload({ only: ['timeReport'], data: { days } })

  return (
    <section aria-labelledby="bi-time" className="space-y-8">
      <div className="flex flex-wrap items-baseline justify-between gap-x-4 gap-y-2 border-b-2 border-ink pb-3">
        <div>
          <h2 id="bi-time" className="text-lg font-semibold">{t('time.section')}</h2>
          <p className="text-xs text-muted-foreground">{t('time.sectionNote')}</p>
        </div>
        <Segmented<Days> value={String(report.days) as Days} label={t('time.period')} options={(['30', '90', '365'] as Days[]).map((v) => [v, t('time.lastDays', { count: v })])} onChange={reload} />
      </div>

      <div className="grid gap-10 lg:grid-cols-[2fr_1fr] [&>*]:min-w-0">
        <div>
          <Head title={t('time.stageAvg')} note={t('time.stageNote')} />
          <SvgBars rows={slowest < 0 ? [] : stageRows} empty={t('bi.noData')} />
        </div>
        <dl className="grid grid-cols-2 content-start gap-x-8 gap-y-6">
          {tiles.map((x) => (
            <div key={x.k} className="border-t-2 border-ink pt-3">
              <dt className="text-sm text-muted-foreground" title={x.hint}>{x.k}</dt>
              <dd>
                <span className="block text-4xl font-bold tracking-tight tabular-nums">{d(avg(x.xs))}</span>
                <span className="mt-1 block text-sm text-muted-foreground">
                  {x.xs.length ? `${t('time.median', { days: hoursText(locale, median(x.xs) ?? 0) })} · ${t('time.finished', { count: x.xs.length })}` : t('time.noFinished')}
                </span>
              </dd>
            </div>
          ))}
        </dl>
      </div>

      <div className="grid gap-10 lg:grid-cols-3 [&>*]:min-w-0">
        <div>
          <Head title={t('time.stale')} note={t('time.staleNote', { days: report.staleDays })} />
          {stale.length === 0 ? (
            <p className="py-3 text-sm text-muted-foreground">{t('time.noStale')}</p>
          ) : (
            <ul className="divide-y">
              {stale.slice(0, 10).map(({ c, r }) => (
                <li key={c.id}>
                  <button type="button" onClick={() => ctx.openCard(c.id)} className="flex w-full items-center gap-4 py-2.5 text-left text-sm hover:bg-paper-2">
                    <span className="min-w-0 flex-1">
                      <span className="block truncate">{c.title}</span>
                      <span className="block truncate text-xs text-muted-foreground">{ctx.stage(c.stage)}</span>
                    </span>
                    <span className="shrink-0 tabular-nums text-ink-3">{t('n.days', { count: r.idleDays ?? 0 })}</span>
                  </button>
                </li>
              ))}
            </ul>
          )}
        </div>
        <div>
          <Head title={t('time.people')} note={t('time.peopleNote')} />
          <SvgBars rows={peopleRows} empty={t('time.noPeople')} />
        </div>
        <div>
          <Head title={t('time.estimates')} note={t('time.estimatesNote')} />
          {estimates.length === 0 ? <p className="py-3 text-sm text-muted-foreground">{t('time.noEstimates')}</p> : <EstimateChart items={estimates} />}
        </div>
      </div>
    </section>
  )
}
