import type { ReactNode } from 'react'
import type { Card, View } from '@/types'
import type { Filter } from '@/components/rumo/filter-bar'
import { DECISIONS, day, decide, doingSub, ideasOf, lateSub, nota, subScore } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { useProject } from '../context'
import { TimeSection } from './time-section'

type Row = { key: string; label: string; ok: number; late: number; on?: boolean; onClick?: () => void }
type Props = { cards: Card[]; filters: Filter[]; onFilters: (f: Filter[]) => void; onDrill: (f: Filter[], to: View) => void }

// Barra empilhada sem trilho: preto em dia, vermelho atrasado (como no design).
function Stack({ ok, late, max }: { ok: number; late: number; max: number }) {
  const { t } = useProject().i18n
  return (
    <span className="flex h-2 gap-px" title={late ? `${ok} ${t('bi.onTime')} · ${late} ${t('bi.lateLegend')}` : undefined}>
      {ok > 0 && <span className="rounded-full bg-ink" style={{ width: `${(ok / max) * 100}%` }} />}
      {late > 0 && <span className="rounded-full bg-danger" style={{ width: `${(late / max) * 100}%` }} />}
    </span>
  )
}

function Legend() {
  const { t } = useProject().i18n
  return (
    <>
      <span className="flex items-center gap-1"><span className="size-2 rounded-sm bg-ink" />{t('bi.onTime')}</span>
      <span className="flex items-center gap-1"><span className="size-2 rounded-sm bg-danger" />{t('bi.lateLegend')}</span>
    </>
  )
}

function Head({ title, note }: { title: string; note: ReactNode }) {
  return (
    <div className="mb-2 flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1 border-b pb-3">
      <h2 className="text-lg font-semibold">{title}</h2>
      <span className="flex flex-wrap items-center gap-3 text-xs text-muted-foreground">{note}</span>
    </div>
  )
}

function Bars({ title, note, rows }: { title: string; note: ReactNode; rows: Row[] }) {
  const { t } = useProject().i18n
  const max = Math.max(1, ...rows.map((r) => r.ok + r.late))
  return (
    <section>
      <Head title={title} note={note} />
      {rows.length === 0 && <p className="py-3 text-sm text-muted-foreground">{t('bi.noData')}</p>}
      <ul className="divide-y">
        {rows.map((r) => (
          <li key={r.key}>
            <button
              type="button"
              onClick={r.onClick}
              disabled={!r.onClick}
              aria-pressed={r.onClick ? !!r.on : undefined}
              className={cn('grid w-full grid-cols-[minmax(96px,1fr)_minmax(80px,1.4fr)_2.5rem] items-center gap-4 py-2.5 text-left text-sm enabled:hover:bg-paper-2', r.on && 'font-semibold')}
            >
              <span className="truncate">{r.label}</span>
              <Stack ok={r.ok} late={r.late} max={max} />
              <span className="text-right tabular-nums">{r.ok + r.late}</span>
            </button>
          </li>
        ))}
      </ul>
    </section>
  )
}

// Como estamos? Visão consolidada por área, etapa e pessoa. Os filtros são os
// mesmos da busca do topo; clicar numa linha filtra por ela.
export function Bi({ cards, filters, onFilters, onDrill }: Props) {
  const ctx = useProject()
  const { t, locale, fmt } = ctx.i18n
  const prioOf = ctx.prioOf
  // Juntando projetos, áreas de mesmo nome se distinguem pelo projeto.
  const projectName = new Map((ctx.project.projects ?? []).map((p) => [p.id, p.name]))
  const areaLabel = (a: { name: string; projectId?: number }) => (ctx.all && a.projectId ? `${a.name} · ${projectName.get(a.projectId) ?? ''}` : a.name)
  const has = (k: Filter['t'], v: string) => filters.some((f) => f.t === k && f.v === v)
  // Um valor por tipo: clicar de novo tira o filtro.
  const toggle = (k: Filter['t'], v: string) => onFilters(has(k, v) ? filters.filter((f) => f.t !== k) : [...filters.filter((f) => f.t !== k), { t: k, v }])
  const areaOn = filters.find((f) => f.t === 'area')?.v ?? null
  // Abre outra tela com um filtro a mais (troca o do mesmo tipo).
  const drill = (to: View, ...add: Filter[]) => onDrill([...filters.filter((f) => !add.some((a) => a.t === f.t)), ...add], to)

  const live = cards.filter((c) => c.stage !== 5)
  // Em andamento: subtarefas abertas; na fila: ideias que esperam decisão.
  const doing = live.flatMap((c) => c.subtasks.filter((s) => doingSub(c, s)).map((s) => ({ c, s })))
  const isLate = (x: (typeof doing)[number]) => lateSub(x.c, x.s, ctx.today)
  const late = doing.filter(isLate)
  const loose = doing.filter(({ s }) => !s.ownerId || !s.dueOn)
  const queued = live.filter((c) => c.stage < 2).reduce((n, c) => n + ideasOf(c).length, 0)
  const done = live.filter((c) => c.stage === 4)
  const hits = done.filter((c) => c.hit === 'hit').length
  const pct = (a: number, b: number) => Math.round((a / b) * 100)
  // Como no design: a área do problema.
  const areaOf = (c: Card) => c.areaId

  const tiles = [
    { k: t('bi.open'), v: String(live.filter((c) => c.stage < 4).length), sub: t('n.executing', { count: live.filter((c) => c.stage === 2).length }), go: () => drill('quadro') },
    { k: t('bi.inUse'), v: String(doing.length), sub: t('n.queued', { count: queued }), go: () => drill('fazer') },
    { k: t('bi.late'), v: String(late.length), sub: doing.length ? t('bi.ofInUse', { pct: pct(late.length, doing.length) }) : t('bi.nothingInUse'), hot: late.length > 0, go: () => drill('fazer', { t: 'sit', v: 'atrasado' }) },
    { k: t('bi.loose'), v: String(loose.length), sub: t('bi.amongInUse'), hot: loose.length > 0, go: () => drill('fazer', { t: 'sit', v: 'sem' }) },
    { k: t('bi.hits'), v: done.length ? `${hits}/${done.length}` : '–', sub: done.length ? t('bi.ofDone', { pct: pct(hits, done.length) }) : t('bi.noneDone'), go: () => drill('medir') },
  ]

  const areas = [...ctx.project.areas.map((a) => ({ id: a.id, name: areaLabel(a) })), { id: 0, name: t('common.noArea') }]
    .map((a) => {
      const list = doing.filter(({ c }) => (areaOf(c) ?? 0) === a.id)
      const fin = done.filter((c) => (areaOf(c) ?? 0) === a.id)
      const scores = list.map(({ c, s }) => subScore(s, prioOf(c))).filter(Boolean)
      // Média só faz sentido num método; "Sem área" pode juntar projetos com métodos diferentes.
      const prios = [...new Map(list.map(({ c }) => prioOf(c)).map((p) => [`${p.method}:${p.mode}`, p])).values()]
      return {
        ...a,
        prio: prios.length === 1 ? prios[0] : null,
        ok: list.filter((x) => !isLate(x)).length,
        late: list.filter(isLate).length,
        ice: scores.length ? scores.reduce((x, y) => x + y, 0) / scores.length : 0,
        goals: fin.length ? `${fin.filter((c) => c.hit === 'hit').length}/${fin.length}` : '–',
        any: list.length + fin.length + live.filter((c) => (areaOf(c) ?? 0) === a.id).length,
      }
    })
    .filter((a) => a.any)
    .sort((a, b) => b.ok + b.late - (a.ok + a.late))
  const areaMax = Math.max(1, ...areas.map((a) => a.ok + a.late))

  const byStage: Row[] = [0, 1, 2, 3, 4].map((i) => ({ key: String(i), label: ctx.stage(i), ok: live.filter((c) => c.stage === i).length, late: 0, onClick: () => drill('quadro', { t: 'etapa', v: String(i) }) }))

  const people = new Map<number, { ok: number; late: number }>()
  doing.forEach((x) => {
    ;[x.s.ownerId ?? 0].forEach((id) => {
      const r = people.get(id) ?? { ok: 0, late: 0 }
      if (isLate(x)) r.late++
      else r.ok++
      people.set(id, r)
    })
  })
  const byWho: Row[] = [...people.entries()]
    .map(([id, r]) => ({ key: String(id), label: id ? (ctx.members.get(id)?.name ?? '?') : t('bi.unassigned'), ...r, onClick: () => (id ? drill('fazer', { t: 'pessoa', v: String(id) }) : drill('fazer', { t: 'sit', v: 'sem' })) }))
    .sort((a, b) => b.ok + b.late - (a.ok + a.late))

  const byPrio: Row[] = DECISIONS.map((d) => ({ key: d, label: t(`decisions.${d}`), ok: doing.filter(({ c, s }) => (s.idea ? decide(s.idea, prioOf(c)) : 'none') === d).length, late: 0, onClick: () => drill('fazer', { t: 'nota', v: d }, { t: 'sit', v: 'uso' }) }))

  const measured = live.filter((c) => c.stage === 3 || c.stage === 4).sort((a, b) => a.stage - b.stage || (a.measureEnd || '').localeCompare(b.measureEnd || ''))

  const delays = late
    .map(({ c, s }) => ({ c, s, days: day(ctx.today) - day(s.dueOn!) }))
    .sort((a, b) => b.days - a.days)
    .slice(0, 8)

  const chip = (on: boolean) => cn('h-9 rounded-lg border px-4 text-sm transition-colors', on ? 'border-ink bg-ink text-paper' : 'border-line-3 bg-paper-3 hover:bg-paper-2')

  return (
    <div className="space-y-10">
      {ctx.project.areas.length > 0 && (
        <div role="group" aria-label={t('filter.kinds.area')} className="flex flex-wrap gap-2">
          <button type="button" aria-pressed={!areaOn} onClick={() => onFilters(filters.filter((f) => f.t !== 'area'))} className={chip(!areaOn)}>
            {t('bi.allAreas')}
          </button>
          {ctx.project.areas.map((a) => (
            <button key={a.id} type="button" aria-pressed={areaOn === String(a.id)} onClick={() => toggle('area', String(a.id))} className={chip(areaOn === String(a.id))}>
              {areaLabel(a)}
            </button>
          ))}
        </div>
      )}

      <dl className="grid grid-cols-2 gap-x-8 gap-y-6 md:grid-cols-3 xl:grid-cols-5">
        {tiles.map((x) => (
          <div key={x.k} className="border-t-2 border-ink pt-3">
            <dt className="text-sm text-muted-foreground">{x.k}</dt>
            <dd>
              <button type="button" onClick={x.go} className="group text-left">
                <span className={cn('block text-5xl font-bold tracking-tight tabular-nums group-hover:underline group-hover:decoration-2 group-hover:underline-offset-4', x.hot && 'text-danger-2')}>{x.v}</span>
                <span className="mt-1 block text-sm text-muted-foreground">{x.sub}</span>
              </button>
            </dd>
          </div>
        ))}
      </dl>

      <section>
        <Head title={t('bi.areas')} note={<>{t('bi.inUse')} <Legend /></>} />
        {areas.length === 0 ? (
          <p className="py-3 text-sm text-muted-foreground">{t('bi.noData')}</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full min-w-[640px] text-sm">
              <thead className="text-xs text-muted-foreground">
                <tr className="border-b">
                  <th className="py-2 text-left font-normal">{t('bi.area')}</th>
                  <th className="w-[40%]" aria-hidden="true" />
                  <th className="py-2 text-right font-normal">{t('bi.colInUse')}</th>
                  <th className="py-2 text-right font-normal">{t('bi.late')}</th>
                  <th className="py-2 text-right font-normal">{t('bi.avgIce')}</th>
                  <th className="py-2 text-right font-normal">{t('bi.goals')}</th>
                </tr>
              </thead>
              <tbody className="divide-y">
                {areas.map((a) => {
                  const on = areaOn === String(a.id)
                  return (
                    <tr key={a.id} className={cn(a.id && 'cursor-pointer hover:bg-paper-2', on && 'font-semibold')} onClick={a.id ? () => toggle('area', String(a.id)) : undefined}>
                      <td className="py-3 pr-4">
                        {a.id ? (
                          <button type="button" aria-pressed={on} className="text-left" onClick={(e) => { e.stopPropagation(); toggle('area', String(a.id)) }}>
                            {a.name}
                          </button>
                        ) : (
                          <span className="text-muted-foreground">{a.name}</span>
                        )}
                      </td>
                      <td className="pr-6"><Stack ok={a.ok} late={a.late} max={areaMax} /></td>
                      <td className="text-right tabular-nums">{a.ok + a.late}</td>
                      <td className={cn('text-right tabular-nums', a.late > 0 && 'text-danger-2')}>{a.late}</td>
                      <td className="text-right tabular-nums">{a.prio ? nota(a.ice, a.prio, locale) : '–'}</td>
                      <td className="text-right tabular-nums">{a.goals}</td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          </div>
        )}
      </section>

      <div className="grid gap-10 lg:grid-cols-3 [&>*]:min-w-0">
        <Bars title={t('bi.stages')} note={t('bi.perStage')} rows={byStage} />
        <Bars title={t('bi.people')} note={<>{t('bi.inUse')} <Legend /></>} rows={byWho} />
        {ctx.ice && <Bars title={t('bi.prio')} note={t('bi.byDecision')} rows={byPrio} />}
      </div>

      <div className="grid gap-10 lg:grid-cols-2 [&>*]:min-w-0">
      <section>
        <Head title={t('bi.delays')} note={t('bi.sinceDue')} />
        {delays.length === 0 ? (
          <p className="py-3 text-sm text-muted-foreground">{t('bi.nothingLate')}</p>
        ) : (
          <ul className="divide-y">
            {delays.map(({ c, s, days }) => {
              const who = (s.ownerId && ctx.members.get(s.ownerId)?.name) || t('bi.unassigned')
              const area = ctx.areas.get(areaOf(c) ?? 0)?.name
              return (
                <li key={s.id}>
                  <button type="button" onClick={() => ctx.openCard(s.id)} className="flex w-full items-center gap-4 py-3 text-left hover:bg-paper-2">
                    <span className="min-w-0 flex-1">
                      <span className="block truncate">{s.title}</span>
                      <span className="block truncate text-xs text-muted-foreground">{[area, who].filter(Boolean).join(' · ')}</span>
                    </span>
                    <span className="shrink-0 text-danger-2 tabular-nums">{t('n.days', { count: days })}</span>
                  </button>
                </li>
              )
            })}
          </ul>
        )}
      </section>
      <section>
        <Head title={t('bi.results')} note={t('bi.resultsNote')} />
        {measured.length === 0 ? (
          <p className="py-3 text-sm text-muted-foreground">{t('bi.noResults')}</p>
        ) : (
          <ul className="divide-y">
            {measured.map((c) => (
              <li key={c.id}>
                <button type="button" onClick={() => ctx.openCard(c.id)} className="flex w-full items-center gap-4 py-3 text-left hover:bg-paper-2">
                  <span className="min-w-0 flex-1">
                    <span className="block truncate">{c.title}</span>
                    <span className="block truncate text-xs text-muted-foreground">
                      {[c.goal && t('measure.goal', { value: c.goal }), c.stage === 4 ? c.resultReal && t('measure.real', { value: c.resultReal }) : c.measureEnd && t('bi.until', { date: fmt(c.measureEnd) })].filter(Boolean).join(' · ')}
                    </span>
                  </span>
                  <span className={cn('shrink-0 text-sm', c.hit === 'hit' ? 'text-ok-fg' : c.hit === 'missed' ? 'text-danger-2' : 'text-muted-foreground')}>
                    {c.stage === 4 ? (c.hit ? t(`hits.${c.hit}`) : t('measure.noHit')) : ctx.stage(3)}
                  </span>
                </button>
              </li>
            ))}
          </ul>
        )}
      </section>
      </div>

      <TimeSection cards={cards} />
    </div>
  )
}
