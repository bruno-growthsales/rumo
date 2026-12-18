import { useEffect, useMemo, useRef, useState, type KeyboardEvent, type PointerEvent } from 'react'
import { ChevronDown, ChevronRight } from 'lucide-react'
import type { Card, GanttInfo } from '@/types'
import { api } from '@/lib/actions'
import { day } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Switch } from '@/components/ui/switch'
import { Label } from '@/components/ui/label'
import { Segmented } from '../segmented'
import { Empty } from '../bits'
import { useProject, type Ctx } from '../context'

type Scale = 'day' | 'week' | 'month'
// Pixels por dia em cada escala.
const PX: Record<Scale, number> = { day: 32, week: 12, month: 4 }
const ROW = 36
const BAR = 20
const HEAD = 40
const HANDLE = 6
// Espaço à direita do gráfico para o nome que fica fora da barra curta.
const TAIL = 260
// Largura aproximada do nome da barra (11px, peso médio), para decidir se cabe dentro.
const textWidth = (s: string) => s.length * 6.4 + 16

const iso = (n: number) => new Date(n * 864e5).toISOString().slice(0, 10)
// Início e fim de um card; só uma das datas conta como um dia.
export const spanOf = (c: Card): [number, number] | null => {
  const s = c.startsOn ?? c.dueDate
  const f = c.dueDate ?? c.startsOn
  return s && f ? [day(s), day(f)] : null
}

type Row = { card: Card; depth: number; hasKids: boolean }
type Drag = { id: number; mode: 'move' | 'start' | 'end'; x0: number; delta: number }

// Árvore pelos cards pai (recolhível): entra no cronograma quem tem data ou tem filho com data.
// Quem não tem nada disso vai para a faixa "Sem data".
function layout(cards: Card[], collapsed: Set<number>) {
  const ids = new Set(cards.map((c) => c.id))
  const kids = new Map<number, Card[]>()
  for (const c of cards) if (c.parentId && ids.has(c.parentId)) kids.set(c.parentId, [...(kids.get(c.parentId) ?? []), c])
  const dated = new Map<number, boolean>()
  const hasDates = (c: Card): boolean => {
    if (!dated.has(c.id)) dated.set(c.id, !!spanOf(c) || (kids.get(c.id) ?? []).some(hasDates))
    return dated.get(c.id)!
  }
  const order = (list: Card[]) => [...list].sort((a, b) => (spanOf(a)?.[0] ?? Infinity) - (spanOf(b)?.[0] ?? Infinity) || a.id - b.id)
  const rows: Row[] = []
  const walk = (list: Card[], depth: number) => {
    for (const c of order(list.filter(hasDates))) {
      const children = kids.get(c.id) ?? []
      rows.push({ card: c, depth, hasKids: children.some(hasDates) })
      if (!collapsed.has(c.id)) walk(children, depth + 1)
    }
  }
  walk(cards.filter((c) => !c.parentId || !ids.has(c.parentId)), 0)
  return { rows, undated: cards.filter((c) => !hasDates(c)), kids }
}

// Resumo do Gantt para o título da tela.
export function ganttAnswer(cards: Card[], info: GanttInfo | undefined, ctx: Ctx): string {
  const { t, fmt } = ctx.i18n
  if (!cards.some(spanOf)) return t('gantt.none')
  const ids = new Set(cards.map((c) => c.id))
  return t('gantt.a', {
    critical: (info?.critical ?? []).filter((id) => ids.has(id)).length,
    conflicts: Object.keys(info?.conflicts ?? {}).filter((id) => ids.has(Number(id))).length,
    date: fmt(info?.finish),
  })
}

// Cronograma (Gantt) em SVG próprio: barras do início ao prazo, hierarquia dos cards filhos,
// setas das dependências (bloqueios), linha de hoje, caminho crítico e conflitos de datas.
// Arrastar a barra (ou as pontas) muda as datas; o teclado faz o mesmo nas barras focadas.
export function Gantt({ cards }: { cards: Card[] }) {
  const ctx = useProject()
  const { t, range } = ctx.i18n
  const info = ctx.project.gantt
  const [scale, setScale] = useState<Scale>(() => (localStorage.getItem('rumo:gantt-scale') as Scale) || 'day')
  const [push, setPush] = useState(() => localStorage.getItem('rumo:gantt-push') === '1')
  const [collapsed, setCollapsed] = useState<Set<number>>(new Set())
  const [drag, setDrag] = useState<Drag | null>(null)
  // Datas já mandadas ao servidor, até a resposta chegar (a barra não volta pro lugar antigo).
  const [pending, setPending] = useState<Map<number, [number, number]>>(new Map())
  useEffect(() => setPending(new Map()), [ctx.project])
  const scroller = useRef<HTMLDivElement>(null)
  // Onde a rolagem está: o nome da barra fica preso no começo visível dela.
  const [scrollLeft, setScrollLeft] = useState(0)
  const frame = useRef(0)
  const onScroll = () => {
    cancelAnimationFrame(frame.current)
    frame.current = requestAnimationFrame(() => setScrollLeft(scroller.current?.scrollLeft ?? 0))
  }

  const px = PX[scale]
  const today = day(ctx.today)
  const critical = useMemo(() => new Set(info?.critical ?? []), [info])
  const conflicts = info?.conflicts ?? {}
  const { rows, undated, kids } = useMemo(() => layout(cards, collapsed), [cards, collapsed])

  // Datas da barra: as do servidor, as já mandadas ou as do arraste em curso.
  const spanNow = (c: Card): [number, number] | null => {
    const base = pending.get(c.id) ?? spanOf(c)
    if (!base || !drag || drag.id !== c.id) return base
    const [s, f] = base
    if (drag.mode === 'move') return [s + drag.delta, f + drag.delta]
    if (drag.mode === 'start') return [Math.min(s + drag.delta, f), f]
    return [s, Math.max(f + drag.delta, s)]
  }
  // Card sem data com filhos datados: uma chave do primeiro início ao último fim dos filhos.
  const summary = (c: Card): [number, number] | null => {
    const spans = (kids.get(c.id) ?? []).map((k) => spanNow(k) ?? summary(k)).filter((x): x is [number, number] => !!x)
    return spans.length ? [Math.min(...spans.map((x) => x[0])), Math.max(...spans.map((x) => x[1]))] : null
  }

  const all = cards.map(spanOf).filter((x): x is [number, number] => !!x)
  const from = Math.min(today, ...all.map((x) => x[0]), ...Object.values(conflicts).map((e) => day(e.startsOn))) - (scale === 'day' ? 3 : 7)
  const to = Math.max(today, ...all.map((x) => x[1]), ...Object.values(conflicts).map((e) => day(e.dueDate))) + (scale === 'month' ? 31 : 10)
  const width = (to - from + 1) * px + TAIL
  const x = (d: number) => (d - from) * px
  const height = HEAD + rows.length * ROW
  const rowOf = new Map(rows.map((r, i) => [r.card.id, i]))
  const y = (i: number) => HEAD + i * ROW + (ROW - BAR) / 2

  // Ao abrir e ao trocar de escala: o começo da barra mais cedo à vista. Se hoje ficaria
  // fora da tela a partir dali (barras muito antigas), a rolagem para perto de hoje.
  const earliest = rows.map((r) => spanOf(r.card)?.[0]).filter((d): d is number => d !== undefined)
  const first = earliest.length ? Math.min(...earliest) : today
  useEffect(() => {
    const el = scroller.current
    if (!el) return
    const start = Math.max(0, x(first) - 24)
    const left = x(today) - start > el.clientWidth - 80 ? Math.max(0, x(today) - el.clientWidth / 3) : start
    el.scrollTo({ left })
    setScrollLeft(el.scrollLeft)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [scale, rows.length > 0])

  if (!cards.length) return <Empty hint={t('emptyState.gantt')} action={{ label: t('emptyState.toBoard'), href: ctx.base }}>{t('gantt.none')}</Empty>

  const save = (c: Card, [s, f]: [number, number]) => {
    const old = spanOf(c)
    if (old && old[0] === s && old[1] === f) return
    setPending((m) => new Map(m).set(c.id, [s, f]))
    // Card só com uma das datas continua só com ela, a não ser que mude a duração.
    const dates = c.startsOn && c.dueDate ? { starts_on: iso(s), due_date: iso(f) } : s === f ? (c.dueDate ? { due_date: iso(f) } : { starts_on: iso(s) }) : { starts_on: iso(s), due_date: iso(f) }
    api.dates(c.id, dates, push)
  }

  const onDown = (c: Card, e: PointerEvent<SVGGElement>) => {
    if (!c.canEdit || e.button !== 0) return
    const span = spanNow(c)!
    const rect = (e.currentTarget as SVGGElement).getBoundingClientRect()
    const local = e.clientX - rect.left
    const w = (span[1] - span[0] + 1) * px
    const mode = local <= HANDLE ? 'start' : local >= w - HANDLE ? 'end' : 'move'
    e.currentTarget.setPointerCapture(e.pointerId)
    setDrag({ id: c.id, mode, x0: e.clientX, delta: 0 })
  }
  const onMove = (e: PointerEvent<SVGGElement>) => {
    if (!drag) return
    const delta = Math.round((e.clientX - drag.x0) / px)
    if (delta !== drag.delta) setDrag({ ...drag, delta })
  }
  const onUp = (c: Card) => {
    if (!drag) return ctx.openCard(c.id)
    const span = spanNow(c)
    setDrag(null)
    if (drag.delta === 0) return ctx.openCard(c.id)
    if (span) save(c, span)
  }
  // Setas movem um dia; Shift muda o prazo; Alt muda o início; Enter abre o card.
  const onKey = (c: Card, e: KeyboardEvent<SVGGElement>) => {
    if (e.key === 'Enter' || e.key === ' ') {
      e.preventDefault()
      return ctx.openCard(c.id)
    }
    if (!c.canEdit || (e.key !== 'ArrowLeft' && e.key !== 'ArrowRight')) return
    e.preventDefault()
    const d = e.key === 'ArrowLeft' ? -1 : 1
    const [s, f] = pending.get(c.id) ?? spanOf(c)!
    save(c, e.shiftKey ? [s, Math.max(s, f + d)] : e.altKey ? [Math.min(f, s + d), f] : [s + d, f + d])
  }

  // Marcas do cabeçalho: cada dia, cada segunda-feira ou cada dia 1.
  const ticks: { d: number; label: string; major: boolean }[] = []
  for (let d = from; d <= to; d++) {
    const date = new Date(d * 864e5)
    const dom = date.getUTCDate()
    if (scale === 'day') ticks.push({ d, label: String(dom), major: dom === 1 || d === from })
    else if (scale === 'week' && date.getUTCDay() === 1) ticks.push({ d, label: ctx.i18n.fmt(iso(d)), major: dom <= 7 })
    else if (scale === 'month' && dom === 1) ticks.push({ d, label: `${ctx.i18n.dict.months[date.getUTCMonth()]} ${date.getUTCFullYear()}`, major: date.getUTCMonth() === 0 })
  }
  const monthLabels = scale === 'day' ? ticks.filter((k) => k.major).map((k) => ({ d: k.d, label: ctx.i18n.dict.months[new Date(k.d * 864e5).getUTCMonth()] })) : []

  // Setas: de onde a dependência sai (fim ou início da predecessora) até onde chega na sucessora.
  const arrows = rows.flatMap(({ card }) =>
    card.links
      .filter((l) => l.kind === 'blocks' && l.out && rowOf.has(l.card.id))
      .flatMap((l) => {
        const a = spanNow(card)
        const succ = rows[rowOf.get(l.card.id)!].card
        const b = spanNow(succ)
        if (!a || !b) return []
        const type = l.type ?? 'fs'
        const x1 = type[0] === 'f' ? x(a[1] + 1) : x(a[0])
        const x2 = type[1] === 's' ? x(b[0]) : x(b[1] + 1)
        const y1 = y(rowOf.get(card.id)!) + BAR / 2
        const y2 = y(rowOf.get(succ.id)!) + BAR / 2
        const bend = type[0] === 'f' ? x1 + 8 : x1 - 8
        const entry = type[1] === 's' ? x2 - 8 : x2 + 8
        // Sem espaço para descer direto: passa entre as linhas e volta até a entrada da barra.
        const mid = y1 + (y2 > y1 ? ROW / 2 : -ROW / 2)
        const fits = type[1] === 's' ? bend <= entry : bend >= entry
        const d = fits ? `M${x1},${y1} H${bend} V${y2} H${x2}` : `M${x1},${y1} H${bend} V${mid} H${entry} V${y2} H${x2}`
        return [{ key: l.id, d, hot: type === 'fs' && critical.has(card.id) && critical.has(succ.id) }]
      }),
  )

  const label = (c: Card, span: [number, number]) => t(c.canEdit ? 'gantt.bar' : 'gantt.readOnly', { title: c.title, range: range(iso(span[0]), iso(span[1])) })

  return (
    <div className="grid gap-4">
      <div className="flex flex-wrap items-center gap-3">
        <Segmented<Scale> value={scale} label={t('gantt.scale')} options={[['day', t('gantt.day')], ['week', t('gantt.week')], ['month', t('gantt.month')]]} onChange={(v) => { setScale(v); localStorage.setItem('rumo:gantt-scale', v) }} />
        <div className="flex items-center gap-2" title={t('gantt.pushHint')}>
          <Switch id="gantt-push" checked={push} onCheckedChange={(v) => { setPush(v); localStorage.setItem('rumo:gantt-push', v ? '1' : '0') }} />
          <Label htmlFor="gantt-push" className="text-sm">{t('gantt.push')}</Label>
        </div>
        <ul className="ml-auto flex flex-wrap items-center gap-3 text-xs text-ink-3" aria-label={t('gantt.help').split('\n')[0]}>
          <li className="flex items-center gap-1.5"><span className="h-2.5 w-5 rounded-sm bg-brand-100" aria-hidden="true" />{t('gantt.onTrack')}</li>
          <li className="flex items-center gap-1.5"><span className="h-2.5 w-5 rounded-sm bg-brand" aria-hidden="true" />{t('gantt.critical')}</li>
          <li className="flex items-center gap-1.5"><span className="h-2.5 w-5 rounded-sm bg-danger" aria-hidden="true" />{t('gantt.late')}</li>
          <li className="flex items-center gap-1.5"><span className="h-2.5 w-5 rounded-sm bg-paper-4" aria-hidden="true" />{t('gantt.done')}</li>
          <li className="flex items-center gap-1.5"><span className="h-2.5 w-5 rounded-sm border border-dashed border-danger" aria-hidden="true" />{t('gantt.conflict')}</li>
          <li className="flex items-center gap-1.5"><span className="h-3 w-px bg-ink" aria-hidden="true" />{t('gantt.today')}</li>
        </ul>
      </div>

      {rows.length > 0 && (
        <div className="flex overflow-hidden rounded-xl border bg-paper-3">
          {/* Nomes dos cards, na mesma altura das linhas do gráfico. */}
          <ul className="w-56 shrink-0 border-r border-line sm:w-72" aria-label={t('gantt.card')}>
            <li style={{ height: HEAD }} className="flex items-end border-b border-line px-3 pb-2 text-xs font-medium text-ink-3">{t('gantt.card')}</li>
            {rows.map(({ card, depth, hasKids }) => (
              <li key={card.id} style={{ height: ROW, paddingLeft: 8 + depth * 16 }} className="flex items-center gap-1 border-b border-line/60 pr-2 text-sm">
                {hasKids ? (
                  <button
                    type="button"
                    className="inline-flex size-6 shrink-0 items-center justify-center rounded text-ink-3 hover:bg-paper-2"
                    aria-expanded={!collapsed.has(card.id)}
                    aria-label={t(collapsed.has(card.id) ? 'gantt.expand' : 'gantt.collapse', { title: card.title })}
                    onClick={() => setCollapsed((s) => { const n = new Set(s); if (n.has(card.id)) n.delete(card.id); else n.add(card.id); return n })}
                  >
                    {collapsed.has(card.id) ? <ChevronRight className="size-4" /> : <ChevronDown className="size-4" />}
                  </button>
                ) : (
                  <span className="w-6 shrink-0" />
                )}
                <button type="button" onClick={() => ctx.openCard(card.id)} className={cn('min-w-0 truncate text-left hover:underline', critical.has(card.id) && 'font-semibold', card.stage === 4 && 'text-ink-3')}>
                  {card.title}
                </button>
              </li>
            ))}
          </ul>
          <div ref={scroller} onScroll={onScroll} className="min-w-0 flex-1 overflow-x-auto">
            <svg width={width} height={height} role="group" aria-label={t('gantt.timeline')} className="block select-none">
              <defs>
                <marker id="gantt-arrow" viewBox="0 0 8 8" refX="7" refY="4" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
                  <path d="M0,0 L8,4 L0,8 z" className="fill-ink-3" />
                </marker>
                <marker id="gantt-arrow-hot" viewBox="0 0 8 8" refX="7" refY="4" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
                  <path d="M0,0 L8,4 L0,8 z" className="fill-ink" />
                </marker>
              </defs>
              {/* Grade e cabeçalho */}
              {ticks.map((k) => (
                <g key={k.d}>
                  <line x1={x(k.d)} x2={x(k.d)} y1={HEAD - 14} y2={height} className={k.major ? 'stroke-line-3' : 'stroke-line'} />
                  <text x={x(k.d) + 3} y={HEAD - 4} className="fill-ink-3 text-[10px]">{k.label}</text>
                </g>
              ))}
              {monthLabels.map((m) => (
                <text key={m.d} x={x(m.d) + 3} y={14} className="fill-ink-2 text-[11px] font-medium">{m.label}</text>
              ))}
              <line x1={0} x2={width} y1={HEAD} y2={HEAD} className="stroke-line" />
              {rows.map((_, i) => (
                <line key={i} x1={0} x2={width} y1={HEAD + (i + 1) * ROW} y2={HEAD + (i + 1) * ROW} className="stroke-line/60" />
              ))}

              {/* Hoje, por baixo das barras: o nome dentro delas fica legível. */}
              <line x1={x(today)} x2={x(today)} y1={HEAD - 14} y2={height} className="stroke-ink" strokeWidth={1.5} />
              <text x={x(today) + 3} y={HEAD - 18} className="fill-ink text-[10px] font-semibold">{t('gantt.today')}</text>

              {arrows.map((a) => (
                <path key={a.key} d={a.d} fill="none" className={a.hot ? 'stroke-ink' : 'stroke-ink-3'} strokeWidth={a.hot ? 1.5 : 1} markerEnd={`url(#${a.hot ? 'gantt-arrow-hot' : 'gantt-arrow'})`} />
              ))}

              {rows.map(({ card }, i) => {
                const span = spanNow(card)
                const top = y(i)
                if (!span) {
                  const sum = summary(card)
                  return sum ? <path key={card.id} d={`M${x(sum[0])},${top + BAR} V${top + 6} H${x(sum[1] + 1)} V${top + BAR}`} fill="none" className="stroke-ink-3" strokeWidth={2} /> : null
                }
                const early = conflicts[String(card.id)]
                const late = card.stage < 4 && !!card.dueDate && card.dueDate < ctx.today
                const hot = critical.has(card.id)
                const w = (span[1] - span[0] + 1) * px
                const done = card.stage === 4
                // Nome sempre inteiro: dentro da barra, preso no começo visível dela, ou logo depois dela.
                const shift = Math.max(0, scrollLeft - x(span[0]))
                const inside = textWidth(card.title) <= w - shift
                const solid = !done && (late || hot)
                return (
                  <g key={card.id}>
                    {early && (
                      <rect x={x(day(early.startsOn))} y={top - 2} width={(day(early.dueDate) - day(early.startsOn) + 1) * px} height={BAR + 4} rx={4} fill="none" className="stroke-danger" strokeDasharray="4 3">
                        <title>{t('gantt.earliest', { range: range(early.startsOn, early.dueDate) })}</title>
                      </rect>
                    )}
                    <g
                      transform={`translate(${x(span[0])},${top})`}
                      tabIndex={0}
                      role="button"
                      aria-label={label(card, span)}
                      aria-description={card.canEdit ? t('gantt.barHint') : undefined}
                      data-card-id={card.id}
                      data-critical={hot || undefined}
                      data-conflict={early ? true : undefined}
                      className={cn('outline-none focus-visible:[&>rect]:stroke-brand-2', card.canEdit ? (drag?.id === card.id && drag.mode === 'move' ? 'cursor-grabbing' : 'cursor-grab') : 'cursor-pointer')}
                      onPointerDown={(e) => onDown(card, e)}
                      onPointerMove={onMove}
                      onPointerUp={() => onUp(card)}
                      onKeyDown={(e) => onKey(card, e)}
                    >
                      <title>{label(card, span) + (early ? ` · ${t('gantt.earliest', { range: range(early.startsOn, early.dueDate) })}` : '')}</title>
                      <rect
                        width={Math.max(w, 4)}
                        height={BAR}
                        rx={4}
                        className={cn(
                          done ? 'fill-paper-4' : late ? 'fill-danger' : hot ? 'fill-brand' : 'fill-brand-100',
                          early ? 'stroke-danger' : late && hot ? 'stroke-ink' : 'stroke-transparent',
                        )}
                        strokeWidth={2}
                      />
                      {/* Pontas: arrastar muda o início ou o fim. */}
                      {card.canEdit && (
                        <>
                          <rect width={HANDLE} height={BAR} className="cursor-ew-resize fill-transparent" />
                          <rect x={Math.max(w, 4) - HANDLE} width={HANDLE} height={BAR} className="cursor-ew-resize fill-transparent" />
                        </>
                      )}
                      <text
                        x={inside ? shift + 8 : Math.max(w, 4) + 6}
                        y={BAR / 2 + 4}
                        className={cn('pointer-events-none text-[11px] font-medium', !inside ? 'fill-ink-2' : solid ? 'fill-paper' : done ? 'fill-ink-4' : 'fill-brand-2')}
                      >
                        {card.title}
                      </text>
                    </g>
                  </g>
                )
              })}

            </svg>
          </div>
        </div>
      )}

      {undated.length > 0 && (
        <section aria-labelledby="sem-data" className="rounded-xl border border-dashed border-line-3 p-4">
          <h2 id="sem-data" className="font-semibold">{t('gantt.undated')} <span className="text-sm font-normal text-ink-3 tabular-nums">· {undated.length}</span></h2>
          <p className="mb-2 text-xs text-ink-3">{t('gantt.undatedHint')}</p>
          <ul className="grid gap-1">
            {undated.map((c) => (
              <li key={c.id} className="flex items-center gap-2 text-sm">
                <button type="button" onClick={() => ctx.openCard(c.id)} className="min-w-0 truncate text-left hover:underline">{c.title}</button>
                {c.canEdit && (
                  <Button variant="outline" size="sm" className="ml-auto h-7" aria-label={t('gantt.defineFor', { title: c.title })} onClick={() => api.dates(c.id, { starts_on: ctx.today, due_date: ctx.today })}>
                    {t('gantt.define')}
                  </Button>
                )}
              </li>
            ))}
          </ul>
        </section>
      )}
    </div>
  )
}
