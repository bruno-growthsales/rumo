import { useState } from 'react'
import type { Card } from '@/types'
import { DECISIONS, day, decision, doingSol, lateSol, solScore } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { useProject } from '../context'

type Row = { key: string; label: string; ok: number; late: number; onClick?: () => void }

function Bars({ title, note, rows, legend }: { title: string; note: string; rows: Row[]; legend?: boolean }) {
  const { t } = useProject().i18n
  const max = Math.max(1, ...rows.map((r) => r.ok + r.late))
  return (
    <section className="rounded-xl border bg-paper-3 p-4">
      <div className="mb-3 flex flex-wrap items-baseline justify-between gap-2">
        <h2 className="text-sm font-semibold">{title}</h2>
        <span className="flex items-center gap-3 text-xs text-muted-foreground">
          {note}
          {legend && (
            <>
              <span className="flex items-center gap-1"><span className="size-2 rounded-full bg-ink" />{t('bi.onTime')}</span>
              <span className="flex items-center gap-1"><span className="size-2 rounded-full bg-danger" />{t('bi.lateLegend')}</span>
            </>
          )}
        </span>
      </div>
      {rows.length === 0 && <p className="text-xs text-muted-foreground">{t('bi.noData')}</p>}
      <ul className="space-y-1.5">
        {rows.map((r) => (
          <li key={r.key}>
            <button type="button" onClick={r.onClick} disabled={!r.onClick} className="grid w-full grid-cols-[minmax(90px,160px)_1fr_auto] items-center gap-3 rounded-md px-1 py-1 text-left text-xs enabled:hover:bg-paper-2">
              <span className="truncate text-ink-3">{r.label}</span>
              <span className="flex h-2.5 overflow-hidden rounded-full bg-paper-4" aria-hidden="true">
                <span className="bg-ink" style={{ width: `${(r.ok / max) * 100}%` }} />
                <span className="bg-danger" style={{ width: `${(r.late / max) * 100}%` }} />
              </span>
              <span className="w-10 text-right tabular-nums">{r.ok + r.late}</span>
            </button>
          </li>
        ))}
      </ul>
    </section>
  )
}

// Como estamos? Visão consolidada por área, etapa e pessoa.
export function Bi({ cards: allCards, onPickArea }: { cards: Card[]; onPickArea?: (areaId: number) => void }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const [area, setArea] = useState<number | null>(null)
  const mode = ctx.project.iceMode
  const cards = allCards.filter((c) => c.stage !== 5 && (!area || c.areaId === area || c.execAreaId === area))
  const doing = cards.flatMap((c) => c.solutions.filter((s) => doingSol(c, s)).map((s) => ({ c, s })))
  const late = doing.filter(({ c, s }) => lateSol(c, s, ctx.today))
  const done = cards.filter((c) => c.stage === 4)
  const hits = done.filter((c) => c.hit === 'hit').length
  const isLate = (x: (typeof doing)[number]) => lateSol(x.c, x.s, ctx.today)

  const tiles = [
    { k: t('bi.open'), v: cards.filter((c) => c.stage < 4).length, sub: t('n.inIdea', { count: cards.filter((c) => c.stage === 0).length }) },
    { k: t('bi.inUse'), v: doing.length, sub: t('n.blocked', { count: doing.filter((x) => x.s.blocked).length }) },
    { k: t('bi.late'), v: late.length, sub: doing.length ? t('bi.ofInUse', { pct: Math.round((late.length / doing.length) * 100) }) : t('bi.nothingInUse'), hot: late.length > 0 },
    { k: t('bi.hits'), v: `${hits}/${done.length}`, sub: done.length ? t('bi.ofDone', { pct: Math.round((hits / done.length) * 100) }) : t('bi.noneDone') },
  ]

  const byArea: Row[] = ctx.project.areas
    .map((a) => {
      const list = doing.filter(({ c }) => (c.execAreaId || c.areaId) === a.id)
      return { key: String(a.id), label: a.name, late: list.filter(isLate).length, ok: list.filter((x) => !isLate(x)).length, onClick: () => setArea(a.id) }
    })
    .filter((r) => r.ok + r.late)
    .sort((a, b) => b.ok + b.late - (a.ok + a.late))

  const byStage: Row[] = [0, 1, 2, 3, 4].map((i) => ({ key: String(i), label: ctx.stage(i), ok: cards.filter((c) => c.stage === i).length, late: 0 }))

  const people = new Map<string, { ok: number; late: number }>()
  doing.forEach((x) => {
    const who = x.s.assigneeIds.length ? x.s.assigneeIds.map((id) => ctx.members.get(id)?.name ?? '?') : [t('bi.unassigned')]
    who.forEach((n) => {
      const r = people.get(n) ?? { ok: 0, late: 0 }
      isLate(x) ? r.late++ : r.ok++
      people.set(n, r)
    })
  })
  const byWho: Row[] = [...people.entries()].map(([label, r]) => ({ key: label, label, ...r })).sort((a, b) => b.ok + b.late - (a.ok + a.late))

  const byPrio: Row[] = DECISIONS.map((d) => ({ key: d, label: t(`decisions.${d}`), ok: doing.filter(({ s }) => decision(solScore(s, mode), mode) === d).length, late: 0 }))

  const delays = late
    .map(({ c, s }) => ({ c, s, days: day(ctx.today) - day(s.effectiveDue!) }))
    .sort((a, b) => b.days - a.days)
    .slice(0, 6)

  return (
    <div className="space-y-4">
      <div role="group" aria-label={t('filter.kinds.area')} className="flex flex-wrap gap-1.5">
        <button type="button" aria-pressed={!area} onClick={() => setArea(null)} className={cn('h-8 rounded-md border px-3 text-xs', !area ? 'border-ink bg-ink text-paper' : 'border-line-3 bg-paper-3')}>
          {t('bi.allAreas')}
        </button>
        {ctx.project.areas.map((a) => (
          <button key={a.id} type="button" aria-pressed={area === a.id} onClick={() => { setArea(a.id); onPickArea?.(a.id) }} className={cn('h-8 rounded-md border px-3 text-xs', area === a.id ? 'border-ink bg-ink text-paper' : 'border-line-3 bg-paper-3')}>
            {a.name}
          </button>
        ))}
      </div>
      <dl className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        {tiles.map((t) => (
          <div key={t.k} className="rounded-xl border bg-paper-3 p-4">
            <dt className="text-xs text-muted-foreground">{t.k}</dt>
            <dd className="mt-1">
              <span className={cn('block text-3xl font-bold tracking-tight tabular-nums', t.hot && 'text-danger-2')}>{t.v}</span>
              <span className="text-xs text-ink-3">{t.sub}</span>
            </dd>
          </div>
        ))}
      </dl>
      <div className="grid gap-3 lg:grid-cols-2">
        <Bars title={t('bi.areas')} note={t('bi.inUse')} rows={byArea} legend />
        <Bars title={t('bi.stages')} note={t('bi.perStage')} rows={byStage} />
        <Bars title={t('bi.people')} note={t('bi.inUse')} rows={byWho} legend />
        <Bars title={t('bi.prio')} note={t('bi.byDecision')} rows={byPrio} />
        <section className="rounded-xl border bg-paper-3 p-4 lg:col-span-2">
          <div className="mb-3 flex items-baseline justify-between">
            <h2 className="text-sm font-semibold">{t('bi.delays')}</h2>
            <span className="text-xs text-muted-foreground">{t('bi.sinceDue')}</span>
          </div>
          {delays.length === 0 ? (
            <p className="text-xs text-muted-foreground">{t('bi.nothingLate')}</p>
          ) : (
            <ul className="divide-y">
              {delays.map(({ c, s, days }) => (
                <li key={s.id}>
                  <button type="button" onClick={() => ctx.editSolution(c, s)} className="flex w-full items-center gap-3 py-2 text-left text-sm hover:bg-paper-2">
                    <span className="w-14 text-right font-semibold text-danger-2 tabular-nums">{days}d</span>
                    <span className="min-w-0 flex-1">
                      <span className="block truncate">{s.title}</span>
                      <span className="block truncate text-xs text-muted-foreground">{c.title}</span>
                    </span>
                  </button>
                </li>
              ))}
            </ul>
          )}
        </section>
      </div>
    </div>
  )
}
