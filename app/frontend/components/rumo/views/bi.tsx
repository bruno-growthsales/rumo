import { useState } from 'react'
import type { Card } from '@/types'
import { DECISIONS, day, doingSol, lateSol, plural, priority, solScore } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { useProject } from '../context'

type Row = { key: string; label: string; ok: number; late: number; onClick?: () => void }

function Bars({ title, note, rows, legend }: { title: string; note: string; rows: Row[]; legend?: boolean }) {
  const max = Math.max(1, ...rows.map((r) => r.ok + r.late))
  return (
    <section className="rounded-xl border bg-paper-3 p-4">
      <div className="mb-3 flex flex-wrap items-baseline justify-between gap-2">
        <h2 className="text-sm font-semibold">{title}</h2>
        <span className="flex items-center gap-3 text-xs text-muted-foreground">
          {note}
          {legend && (
            <>
              <span className="flex items-center gap-1"><span className="size-2 rounded-full bg-ink" />em dia</span>
              <span className="flex items-center gap-1"><span className="size-2 rounded-full bg-terra" />atrasadas</span>
            </>
          )}
        </span>
      </div>
      {rows.length === 0 && <p className="text-xs text-muted-foreground">Sem dados.</p>}
      <ul className="space-y-1.5">
        {rows.map((r) => (
          <li key={r.key}>
            <button type="button" onClick={r.onClick} disabled={!r.onClick} className="grid w-full grid-cols-[minmax(90px,160px)_1fr_auto] items-center gap-3 rounded-md px-1 py-1 text-left text-xs enabled:hover:bg-paper-2">
              <span className="truncate text-ink-3">{r.label}</span>
              <span className="flex h-2.5 overflow-hidden rounded-full bg-paper-4" aria-hidden="true">
                <span className="bg-ink" style={{ width: `${(r.ok / max) * 100}%` }} />
                <span className="bg-terra" style={{ width: `${(r.late / max) * 100}%` }} />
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
  const [area, setArea] = useState<number | null>(null)
  const mode = ctx.project.iceMode
  const cards = allCards.filter((c) => c.stage !== 5 && (!area || c.areaId === area || c.execAreaId === area))
  const doing = cards.flatMap((c) => c.solutions.filter((s) => doingSol(c, s)).map((s) => ({ c, s })))
  const late = doing.filter(({ c, s }) => lateSol(c, s, ctx.today))
  const done = cards.filter((c) => c.stage === 4)
  const hits = done.filter((c) => c.hit === 'Atingiu').length
  const isLate = (x: (typeof doing)[number]) => lateSol(x.c, x.s, ctx.today)

  const tiles = [
    { k: 'Problemas abertos', v: cards.filter((c) => c.stage < 4).length, sub: plural(cards.filter((c) => c.stage === 0).length, 'na etapa Ideia', 'na etapa Ideia') },
    { k: 'Soluções em uso', v: doing.length, sub: plural(doing.filter((x) => x.s.blocked).length, 'travada', 'travadas') },
    { k: 'Atrasadas', v: late.length, sub: doing.length ? `${Math.round((late.length / doing.length) * 100)}% do que está em uso` : 'nada em uso', hot: late.length > 0 },
    { k: 'Metas atingidas', v: `${hits}/${done.length}`, sub: done.length ? `${Math.round((hits / done.length) * 100)}% dos finalizados` : 'nenhum finalizado' },
  ]

  const byArea: Row[] = ctx.project.areas
    .map((a) => {
      const list = doing.filter(({ c }) => (c.execAreaId || c.areaId) === a.id)
      return { key: String(a.id), label: a.name, late: list.filter(isLate).length, ok: list.filter((x) => !isLate(x)).length, onClick: () => setArea(a.id) }
    })
    .filter((r) => r.ok + r.late)
    .sort((a, b) => b.ok + b.late - (a.ok + a.late))

  const byStage: Row[] = ctx.stageNames.slice(0, 5).map((n, i) => ({ key: n, label: n, ok: cards.filter((c) => c.stage === i).length, late: 0 }))

  const people = new Map<string, { ok: number; late: number }>()
  doing.forEach((x) => {
    const who = x.s.assigneeIds.length ? x.s.assigneeIds.map((id) => ctx.members.get(id)?.name ?? '?') : ['Sem responsável']
    who.forEach((n) => {
      const r = people.get(n) ?? { ok: 0, late: 0 }
      isLate(x) ? r.late++ : r.ok++
      people.set(n, r)
    })
  })
  const byWho: Row[] = [...people.entries()].map(([label, r]) => ({ key: label, label, ...r })).sort((a, b) => b.ok + b.late - (a.ok + a.late))

  const byPrio: Row[] = DECISIONS.map((d) => ({ key: d, label: d, ok: doing.filter(({ s }) => priority(solScore(s, mode), mode) === d).length, late: 0 }))

  const delays = late
    .map(({ c, s }) => ({ c, s, days: day(ctx.today) - day(s.effectiveDue!) }))
    .sort((a, b) => b.days - a.days)
    .slice(0, 6)

  return (
    <div className="space-y-4">
      <div role="group" aria-label="Área" className="flex flex-wrap gap-1.5">
        <button type="button" aria-pressed={!area} onClick={() => setArea(null)} className={cn('h-8 rounded-md border px-3 text-xs', !area ? 'border-ink bg-ink text-paper' : 'border-line-3 bg-paper-3')}>
          Todas as áreas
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
              <span className={cn('block text-3xl font-bold tracking-tight tabular-nums', t.hot && 'text-terra-2')}>{t.v}</span>
              <span className="text-xs text-ink-3">{t.sub}</span>
            </dd>
          </div>
        ))}
      </dl>
      <div className="grid gap-3 lg:grid-cols-2">
        <Bars title="Áreas" note="Soluções em uso" rows={byArea} legend />
        <Bars title="Etapas" note="Problemas em cada etapa" rows={byStage} />
        <Bars title="Pessoas" note="Soluções em uso" rows={byWho} legend />
        <Bars title="Nota do que está em uso" note="Soluções por decisão do ICE" rows={byPrio} />
        <section className="rounded-xl border bg-paper-3 p-4 lg:col-span-2">
          <div className="mb-3 flex items-baseline justify-between">
            <h2 className="text-sm font-semibold">Maiores atrasos</h2>
            <span className="text-xs text-muted-foreground">Dias desde o prazo</span>
          </div>
          {delays.length === 0 ? (
            <p className="text-xs text-muted-foreground">Nada atrasado.</p>
          ) : (
            <ul className="divide-y">
              {delays.map(({ c, s, days }) => (
                <li key={s.id}>
                  <button type="button" onClick={() => ctx.editSolution(c, s)} className="flex w-full items-center gap-3 py-2 text-left text-sm hover:bg-paper-2">
                    <span className="w-14 text-right font-semibold text-terra-2 tabular-nums">{days}d</span>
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
