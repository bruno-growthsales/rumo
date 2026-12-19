import { useEffect, useRef, useState } from 'react'
import { ArrowDown, ArrowRight, ArrowUp, CornerDownRight, ListTree, MessageSquare, MoveHorizontal, Plus } from 'lucide-react'
import type { Card } from '@/types'
import { api } from '@/lib/actions'
import { COLORS, bestOf, byCardRank, byRank, day, dueOf, ideasOf, lateSub, nota, openSubs, progress, rootsOf, score as scoreOf, showsIdeas, solScore, used } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuSeparator, DropdownMenuTrigger } from '@/components/ui/dropdown-menu'
import { Bar } from '../bits'
import { PeoplePicker } from '../person'
import { HealthBadge } from '../status-updates'
import { peopleOf, useProject } from '../context'
import { BlockedBadge } from '../links'
import { CategoryTag } from '../ice'

const LIMIT = 8
export type Order = 'score' | 'manual'

// Kanban. Arrastar para outra coluna muda a etapa; na ordem manual,
// arrastar dentro da coluna muda a posição (só gestores). O menu "Mover"
// de cada card faz o mesmo pelo teclado. Por padrão só os cards raiz, com o contador
// de filhos; nested mostra também os cards filhos, cada um na coluna da sua etapa.
export function Board({ cards: all, canceled, order, nested = false }: { cards: Card[]; canceled: Card[]; order: Order; nested?: boolean }) {
  const cards = nested ? all : rootsOf(all)
  const ctx = useProject()
  const { t } = ctx.i18n
  const [over, setOver] = useState<{ col: number; before: number | null } | null>(null)
  const [expanded, setExpanded] = useState<Record<number, boolean>>({})
  const [showCanceled, setShowCanceled] = useState(false)
  // Card movido pelo menu: quando os dados voltam, o foco volta para ele e o
  // leitor de tela anuncia onde ficou. Se o servidor recusou por requisito,
  // a página abre o modal rápido do card mostrando o que falta.
  const moving = useRef<{ id: number; stage: number } | null>(null)
  const [said, setSaid] = useState('')
  const manual = order === 'manual'
  const rank = byCardRank(ctx.prioOf)

  // Sem nota (ICE desligado ou empate), vale o prazo mais próximo e depois a ordem manual.
  const byDue = (a: Card, b: Card) => (dueOf(a) ?? '9999').localeCompare(dueOf(b) ?? '9999')
  const columnCards = (i: number) =>
    cards.filter((c) => c.stage === i).sort((a, b) => (manual ? a.position - b.position || a.id - b.id : i < 4 ? rank(a, b) || byDue(a, b) || a.position - b.position : 0))

  const drop = (col: number, before: number | null, id: number) => {
    const card = cards.find((c) => c.id === id)
    if (!card) return
    if (card.stage !== col) return api.move(id, col, 'board')
    if (!manual || !ctx.permission.manager) return
    const ids = columnCards(col).map((c) => c.id).filter((x) => x !== id)
    const at = before === null ? ids.length : ids.indexOf(before)
    ids.splice(at < 0 ? ids.length : at, 0, id)
    api.reorderCards(card.projectId, ids, 'board')
  }

  const moveTo = (c: Card, col: number) => {
    moving.current = { id: c.id, stage: col }
    drop(col, null, c.id)
  }
  const shift = (c: Card, dir: -1 | 1) => {
    const list = columnCards(c.stage)
    const at = list.findIndex((x) => x.id === c.id)
    const before = dir < 0 ? list[at - 1]?.id : (list[at + 2]?.id ?? null)
    if (before === undefined) return
    moving.current = { id: c.id, stage: c.stage }
    drop(c.stage, before, c.id)
  }

  useEffect(() => {
    const m = moving.current
    const card = m && cards.find((c) => c.id === m.id)
    if (!m || !card) return
    moving.current = null
    if (card.stage === m.stage) setSaid(t('board.movedTo', { title: card.title, stage: ctx.stage(card.stage) }))
    document.querySelector<HTMLElement>(`[data-move="${card.id}"]`)?.focus()
  }, [cards]) // eslint-disable-line react-hooks/exhaustive-deps

  return (
    <div>
      <p role="status" className="sr-only">{said}</p>
      <div className="-mx-4 overflow-x-auto px-4 pb-4 md:-mx-6 md:px-6">
        <div className="grid min-w-[1100px] grid-cols-5 gap-3 border-t pt-4">
          {[0, 1, 2, 3, 4].map((i) => {
            const list = columnCards(i)
            const shown = expanded[i] ? list : list.slice(0, LIMIT)
            const color = ctx.project.board.stages[i]?.color ?? 'cinza'
            return (
              <section
                key={i}
                aria-label={ctx.stage(i)}
                onDragOver={(e) => {
                  // Mover vale por card: a coluna aceita se algum card da tela puder mudar de etapa.
                  if (!cards.some((c) => c.canMove)) return
                  e.preventDefault()
                  if (over?.col !== i) setOver({ col: i, before: null })
                }}
                onDragLeave={(e) => !e.currentTarget.contains(e.relatedTarget as Node) && setOver(null)}
                onDrop={(e) => {
                  e.preventDefault()
                  const id = Number(e.dataTransfer.getData('text/plain'))
                  const before = over?.before ?? null
                  setOver(null)
                  if (id) drop(i, before, id)
                }}
                className={cn('flex min-h-[320px] flex-col gap-2 rounded-xl p-1 transition-colors', over?.col === i && 'bg-paper-2 ring-2 ring-brand/30')}
              >
                <div className="flex items-center justify-between px-1 pb-1">
                  {/* Etapa como etiqueta na cor dela, como no design. */}
                  <h2 className="inline-flex h-7 items-center rounded-full px-3 text-[13px] font-semibold tracking-tight" style={{ background: COLORS[color].bg, color: COLORS[color].fg }}>
                    {ctx.stage(i)}
                  </h2>
                  <span className="font-mono text-xs text-muted-foreground tabular-nums">{list.length}</span>
                </div>
                {shown.map((c) => (
                  <div
                    key={c.id}
                    onDragOver={(e) => {
                      if (!manual) return
                      e.preventDefault()
                      e.stopPropagation()
                      if (over?.before !== c.id) setOver({ col: i, before: c.id })
                    }}
                    className={cn(manual && over?.col === i && over.before === c.id && 'border-t-2 border-brand pt-1')}
                  >
                    <BoardCard card={c} onMove={(col) => moveTo(c, col)} onShift={manual && ctx.permission.manager ? (dir) => shift(c, dir) : undefined} first={c.id === list[0].id} last={c.id === list[list.length - 1].id} />
                  </div>
                ))}
                {list.length > LIMIT && (
                  <button type="button" className="h-9 rounded-md text-xs text-muted-foreground hover:bg-paper-4" onClick={() => setExpanded({ ...expanded, [i]: !expanded[i] })}>
                    {expanded[i] ? t('common.showLess') : t('common.moreN', { count: list.length - LIMIT })}
                  </button>
                )}
                {!list.length && <p className="px-2 py-6 text-center text-xs text-muted-foreground">{ctx.i18n.list('stageHints')[i]}</p>}
              </section>
            )
          })}
        </div>
      </div>
      {canceled.length > 0 && (
        <div className="mt-2">
          <Button variant="ghost" size="sm" onClick={() => setShowCanceled(!showCanceled)}>
            {showCanceled ? t('board.hideCanceled') : t('board.canceled', { count: canceled.length })}
          </Button>
          {showCanceled && (
            <div className="mt-2 flex flex-wrap gap-2">
              {canceled.map((c) => (
                <button key={c.id} type="button" onClick={() => ctx.openCard(c.id)} className="flex max-w-[320px] flex-col rounded-lg border bg-paper-3 px-3 py-2 text-left">
                  <span className="truncate text-sm text-ink-3 line-through decoration-muted-2">{c.title}</span>
                  <span className="truncate text-xs text-muted-foreground">{c.cancelReason}</span>
                </button>
              ))}
            </div>
          )}
        </div>
      )}
    </div>
  )
}

function BoardCard({ card: c, onMove, onShift, first, last }: { card: Card; onMove: (col: number) => void; onShift?: (dir: -1 | 1) => void; first: boolean; last: boolean }) {
  const ctx = useProject()
  const { t, fmt, locale } = ctx.i18n
  // Priorização, permissões e pessoas vêm do projeto do card (na visão "Todos os projetos" variam).
  const scope = ctx.scopeOf(c)
  const prio = scope.prio
  const ice = c.scored
  // Impacto × Esforço e MoSCoW: o quadrante ou a categoria da melhor ideia aparece no card enquanto se decide.
  const best = ice && (prio.method === 'matrix' || prio.method === 'moscow') && showsIdeas(c) ? bestOf(c, prio) : null
  const task = scope.flow === 'tasks'
  // Subtarefas do card; sem elas, as ideias mais bem avaliadas (as que esperam decisão).
  // Nos problemas, até o Planejamento, as ideias; depois (e nas tarefas), as subtarefas.
  const items = (task || c.stage >= 2) && used(c).length
    ? used(c).map((s) => ({ key: `k${s.id}`, title: s.title, done: s.done, score: s.idea ? scoreOf(s.idea, prio) : null, open: () => ctx.openCard(s.id) }))
    : (!showsIdeas(c) ? [] : [...ideasOf(c)].sort(byRank(prio))).map((s) => ({ key: `i${s.id}`, title: s.title, done: false, score: solScore(s, prio), open: () => ctx.editSolution(c, s) }))
  const sols = items.slice(0, 2)
  const more = items.length - sols.length
  const [done, total] = progress(c)
  const due = dueOf(c)
  const late = (c.stage === 2 && openSubs(c).some((s) => lateSub(c, s, ctx.today))) || (!!c.dueDate && c.stage < 4 && c.dueDate < ctx.today)
  const owner = peopleOf(ctx, c.ownerId ? [c.ownerId] : [])
  const parent = c.parentId ? ctx.project.cards.find((x) => x.id === c.parentId) : undefined
  // Rodapé por etapa, como no protótipo: plano (requisitos), andamento, medição, resultado.
  const reqs = c.requirements
  const left = c.measureEnd ? day(c.measureEnd) - day(ctx.today) : 0
  const bar: [number, number] | null =
    task ? (c.stage < 4 && total ? [done, total] : null) : c.stage === 1 ? [reqs.filter((r) => r.ok).length, reqs.length] : c.stage === 2 ? [done, total] : c.stage === 3 && c.measureStart && c.measureEnd ? [day(ctx.today) - day(c.measureStart), day(c.measureEnd) - day(c.measureStart) || 1] : null
  // Tarefa: andamento das subtarefas e prazo, em qualquer etapa.
  const taskFooter = [total ? `${done}/${total}` : '', due ? fmt(due) : ''].filter(Boolean).join(' · ')
  const footer = task && c.stage < 4
    ? taskFooter
    : c.stage === 0
      ? ideasOf(c).length ? t('n.ideas', { count: ideasOf(c).length }) : t('board.noIdeas')
      : c.stage === 1
        ? `${reqs.filter((r) => r.ok).length}/${reqs.length}`
        : c.stage === 2
          ? total ? `${done}/${total}${due ? ' · ' + fmt(due) : ''}` : t('board.noSolution')
          : c.stage === 3
            ? !c.measureEnd ? t('board.defineMeasure') : left > 0 ? t('n.days', { count: left }) : t('measure.record')
            : [c.hit && t(`hits.${c.hit}`), c.resultReal].filter(Boolean).join(' · ') || t('board.noResult')
  const tone = c.stage === 4 ? (c.hit === 'hit' ? 'text-ok-fg' : 'text-danger-2') : late || (c.stage === 3 && c.measureEnd && left <= 0) ? 'text-danger-2' : 'text-muted-foreground'

  return (
    <article
      draggable={c.canMove}
      onDragStart={(e) => {
        e.dataTransfer.setData('text/plain', String(c.id))
        e.dataTransfer.effectAllowed = 'move'
      }}
      className="group rounded-lg border border-line bg-paper-3 p-3 shadow-card transition-shadow hover:shadow-md"
    >
      <button type="button" onClick={() => ctx.openCard(c.id)} className="block w-full text-left text-[13.5px] leading-snug font-medium text-ink">
        {c.title}
      </button>
      {ctx.all && <p className="mt-0.5 truncate text-xs text-muted-foreground">{scope.name}</p>}
      <BlockedBadge card={c} className="mt-1.5" />
      {best && <CategoryTag value={best} prio={prio} className="mt-1.5" />}
      {parent && (
        <p className="mt-0.5 flex items-center gap-1 truncate text-xs text-muted-foreground">
          <CornerDownRight className="size-3 shrink-0" aria-hidden="true" />
          <span className="truncate">{t('board.inParent', { title: parent.title })}</span>
        </p>
      )}
      {sols.length > 0 && (
        <ul className="mt-2 space-y-1">
          {sols.map((s) => (
            <li key={s.key}>
              <button type="button" onClick={s.open} className="flex w-full items-start gap-2 rounded-md py-1 text-left text-[13px] text-ink-3 hover:text-ink">
                <span className={cn('line-clamp-2 flex-1', s.done && 'line-through decoration-muted-2')}>{s.title}</span>
                {ice && s.score !== null && <span className="text-muted-foreground tabular-nums">{nota(s.score, prio, locale)}</span>}
              </button>
            </li>
          ))}
          {more > 0 && <li className="text-xs text-muted-foreground">{t('common.moreN', { count: more })}</li>}
        </ul>
      )}
      <div className="mt-2.5 flex items-center gap-2">
        {(task || c.stage > 0) && c.stage < 5 && (
          <PeoplePicker members={scope.members} value={owner.map((m) => m.id)} multiple={false} need={!task && c.stage === 1 && !owner.length} disabled={!c.canEdit || (!task && c.stage > 2)} label={t('card.fields.owner')} onChange={(ids) => api.updateCard(c.id, { owner_id: ids[0] ?? null }, 'board')} />
        )}
        <span className={cn('flex min-w-0 flex-1 items-center gap-2 text-xs', tone)}>
          {bar && bar[1] > 0 && <Bar value={Math.max(0, Math.min(bar[0], bar[1]))} total={bar[1]} late={late} className="w-14" />}
          {/* Na etapa Ideia, "ideia" é a solução ainda não escolhida: a dica explica no próprio card. */}
          <span className="truncate" title={!task && c.stage === 0 ? t('n.ideasHint') : undefined}>{footer}</span>
        </span>
        {c.childrenTotal > 0 && (
          <span className="inline-flex items-center gap-1 text-xs text-muted-foreground tabular-nums" aria-label={`${t('n.children', { count: c.childrenTotal })}: ${t('card.kids.progress', { done: c.childrenDone, total: c.childrenTotal })}`}>
            <ListTree className="size-3.5" aria-hidden="true" />
            {c.childrenDone}/{c.childrenTotal}
          </span>
        )}
        {c.status && <HealthBadge health={c.status.health} />}
        {c.commentCount > 0 && <span className="inline-flex items-center gap-1 text-xs text-muted-foreground" aria-label={t('n.comments', { count: c.commentCount })}><MessageSquare className="size-3.5" aria-hidden="true" />{c.commentCount}</span>}
        {c.canMove && (
          <DropdownMenu>
            <DropdownMenuTrigger asChild>
              <button
                type="button"
                data-move={c.id}
                className="inline-flex size-7 items-center justify-center rounded-md text-muted-foreground opacity-0 group-hover:opacity-100 focus:opacity-100 hover:bg-paper-2 data-[state=open]:opacity-100"
                aria-label={t('board.move', { title: c.title })}
              >
                <MoveHorizontal className="size-4" aria-hidden="true" />
              </button>
            </DropdownMenuTrigger>
            <DropdownMenuContent align="end" className="w-auto whitespace-nowrap" onCloseAutoFocus={(e) => e.preventDefault()}>
              {[0, 1, 2, 3, 4].filter((i) => i !== c.stage).map((i) => (
                <DropdownMenuItem key={i} onSelect={() => onMove(i)}>
                  <ArrowRight aria-hidden="true" />
                  {t('card.moveTo', { stage: ctx.stage(i) })}
                </DropdownMenuItem>
              ))}
              {onShift && (
                <>
                  <DropdownMenuSeparator />
                  <DropdownMenuItem disabled={first} onSelect={() => onShift(-1)}>
                    <ArrowUp aria-hidden="true" />
                    {t('board.up')}
                  </DropdownMenuItem>
                  <DropdownMenuItem disabled={last} onSelect={() => onShift(1)}>
                    <ArrowDown aria-hidden="true" />
                    {t('board.down')}
                  </DropdownMenuItem>
                </>
              )}
            </DropdownMenuContent>
          </DropdownMenu>
        )}
        {c.canEdit && c.stage < 4 && (
          <button
            type="button"
            onClick={() => ctx.quickCard(c.id, true)}
            className="inline-flex size-7 items-center justify-center rounded-md text-brand hover:bg-brand-50"
            aria-label={showsIdeas(c) ? t('board.newIdeaIn', { title: c.title }) : t('board.newSubtaskIn', { title: c.title })}
          >
            <Plus className="size-4" aria-hidden="true" />
          </button>
        )}
      </div>
    </article>
  )
}
