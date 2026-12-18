import { Link } from '@inertiajs/react'
import type { Journey, JourneyEvent, JourneyMilestone, StrategyLogEntry } from '@/types'
import { useI18n, type Key } from '@/lib/i18n'
import { fmtYear, strategyLogText } from './strategy'
import { HealthBadge } from './status-updates'
import { viaText } from './log-text'

// Número de leitura com a unidade, no formato do idioma.
const reading = (locale: string, value: number, unit: string | null) => `${value.toLocaleString(locale)}${unit ? ` ${unit}` : ''}`

// Jornada do objetivo: metas, leituras e marcos das iniciativas numa linha do tempo, por dia.
// Card de projeto que a pessoa não acessa aparece só como contagem (o servidor já tira o título).
export function JourneyTimeline({ journey }: { journey: Journey }) {
  const i18n = useI18n()
  const { t } = i18n
  const milestone = (m: JourneyMilestone) => t(`journey.milestones.${m}` as Key)
  const days = [...new Set([...journey.events.map((e) => e.on), ...journey.hidden.map((h) => h.on)])].sort().reverse()
  return (
    <section aria-labelledby="jornada" className="mt-8 grid gap-2">
      <h2 id="jornada" className="text-lg font-semibold tracking-tight">{t('journey.title')}</h2>
      <p className="text-xs text-ink-3">{t('journey.hint')}</p>
      {!days.length && <p className="text-sm text-muted-foreground">{t('journey.empty')}</p>}
      {journey.hiddenCount > 0 && <p className="text-xs text-ink-3">{t('journey.hidden', { count: journey.hiddenCount })}</p>}
      <ol className="grid gap-4 border-l border-line-3 pl-4">
        {days.map((on) => (
          <li key={on} className="relative grid gap-1.5">
            <span className="absolute top-1.5 -left-[21px] size-2.5 rounded-full bg-brand" aria-hidden="true" />
            <h3 className="text-xs font-medium text-ink-3 tabular-nums">{fmtYear(i18n, on)}</h3>
            <ul className="grid gap-1.5 text-sm">
              {journey.events.filter((e) => e.on === on).map((e, i) => (
                <li key={`${e.type}-${e.at}-${i}`} className="flex flex-wrap items-center gap-x-2 text-ink-2">
                  <EventLine e={e} milestone={milestone} />
                </li>
              ))}
              {journey.hidden.filter((h) => h.on === on).map((h) => (
                <li key={`hidden-${h.milestone}`} className="text-ink-3 italic">
                  {t('journey.hiddenDay', { count: h.count, milestone: milestone(h.milestone).toLowerCase() })}
                </li>
              ))}
            </ul>
          </li>
        ))}
      </ol>
    </section>
  )
}

function EventLine({ e, milestone }: { e: JourneyEvent; milestone: (m: JourneyMilestone) => string }) {
  const i18n = useI18n()
  const { t } = i18n
  const meta = (by: string, via?: string | null) => <span className="text-xs text-ink-3">· {by}{via !== undefined && ` · ${viaText(i18n, via ?? null)}`}</span>
  if (e.type === 'reading') {
    return (
      <>
        <span className="font-medium">{e.metric.name}</span>
        <span>{t('journey.reading', { value: reading(i18n.locale, e.value, e.metric.unit) })}</span>
        {meta(e.by, e.via)}
      </>
    )
  }
  if (e.type === 'log') {
    const { label, from, to } = strategyLogText(i18n, { ...e, seq: 0, subject: '' } as StrategyLogEntry)
    return (
      <>
        <span className="font-medium">{label}</span>
        {e.label && <span className="text-ink-3">{e.label}</span>}
        {(from || to) && <span>{from ? `${from} → ${to || t('log.empty')}` : to}</span>}
        {meta(e.by, e.via)}
      </>
    )
  }
  return (
    <>
      <span className="font-medium">{milestone(e.milestone)}</span>
      <Link href={`/projects/${e.card.projectId}?card=${e.card.id}`} className="underline-offset-2 hover:underline">{e.card.title}</Link>
      <span className="text-xs text-ink-3">({e.card.projectName})</span>
      {e.health && <HealthBadge health={e.health} />}
      {e.note && <span className="text-ink-3">“{e.note}”</span>}
      {meta(e.by, e.via)}
    </>
  )
}
