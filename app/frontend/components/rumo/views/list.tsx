import { useEffect, useState, type ReactNode } from 'react'
import { ChevronDown, ChevronRight, Plus } from 'lucide-react'
import type { Card, Color, Solution } from '@/types'
import { api } from '@/lib/actions'
import { COLORS, DECISION_COLOR, byCardRank, byRank, cardScore, childrenOf, columnName, decision, dueOf, lateSol, nota, progress, rootsOf, solScore } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { Bar, DateRange, Pill } from '../bits'
import { PeoplePicker } from '../person'
import { areaName, useProject } from '../context'
import { BlockedBadge } from '../links'

const WIDTH: Record<string, string> = { etapa: '150px', ice: '56px', decisao: '100px', who: '96px', due: '160px', progresso: '130px', area: '150px', goal: '140px' }
const VIA = 'list'

// Select pequeno pintado com a cor da etapa (ou do uso), como no design.
function ColorSelect({ value, color, options, onChange, label, disabled, plain }: { value: string; color: Color; options: [string, string][]; onChange: (v: string) => void; label: string; disabled?: boolean; plain?: boolean }) {
  return (
    <Select value={value} onValueChange={onChange} disabled={disabled}>
      <SelectTrigger size="sm" className={cn('h-8 w-full border-transparent text-xs font-medium', plain && 'bg-transparent hover:border-line-3')} style={plain ? undefined : { background: COLORS[color].bg, color: COLORS[color].fg }} aria-label={label}>
        <SelectValue />
      </SelectTrigger>
      <SelectContent>
        {options.map(([v, l]) => (
          <SelectItem key={v} value={v}>
            {l}
          </SelectItem>
        ))}
      </SelectContent>
    </Select>
  )
}

// Meta editável na própria linha: salva ao sair do campo ou com Enter.
function InlineText({ value, onSave, label, disabled }: { value: string | null; onSave: (v: string) => void; label: string; disabled?: boolean }) {
  const [v, setV] = useState(value ?? '')
  useEffect(() => setV(value ?? ''), [value])
  return (
    <input
      value={v}
      disabled={disabled}
      aria-label={label}
      placeholder="–"
      onChange={(e) => setV(e.target.value)}
      onBlur={() => v !== (value ?? '') && onSave(v)}
      onKeyDown={(e) => e.key === 'Enter' && (e.target as HTMLInputElement).blur()}
      className="h-8 w-full truncate rounded-md border border-transparent bg-transparent px-2 text-xs text-ink-3 hover:border-line-3 focus:border-ring focus:outline-none disabled:hover:border-transparent"
    />
  )
}

// Lista agrupada por etapa, editável na própria linha. As colunas visíveis vêm da configuração do projeto.
export function ListView({ cards }: { cards: Card[] }) {
  const ctx = useProject()
  const { t, locale, fmt } = ctx.i18n
  const [closed, setClosed] = useState<Record<number, boolean>>({})
  const [all, setAll] = useState<Record<number, boolean>>({})
  // Sem ICE em nenhum projeto da tela, as colunas de nota e decisão somem.
  const cols = ctx.project.board.listColumns.filter((c) => ctx.ice || (c !== 'ice' && c !== 'decisao'))
  const grid = { gridTemplateColumns: `minmax(260px,1fr) ${cols.map((c) => WIDTH[c] ?? '120px').join(' ')}` }
  const stageColor = (i: number): Color => ctx.project.board.stages[i]?.color ?? 'cinza'
  const stages: [string, string][] = [0, 1, 2, 3, 4].map((i) => [String(i), ctx.stage(i)])

  // Modo ICE, permissões, pessoas e áreas vêm do projeto do card ("Todos os projetos").
  const cardCells = (c: Card): Record<string, ReactNode> => {
    const scope = ctx.scopeOf(c)
    const mode = scope.iceMode
    const [done, total] = progress(c)
    const score = cardScore(c, mode)
    const due = dueOf(c)
    const task = scope.flow === 'tasks'
    const late = (c.stage === 2 && c.solutions.some((s) => lateSol(c, s, ctx.today))) || (!!c.dueDate && c.stage < 4 && c.dueDate < ctx.today)
    return {
      etapa: <ColorSelect value={String(c.stage)} color={stageColor(c.stage)} options={stages} disabled={!c.canMove} label={t('list.stageOf', { title: c.title })} onChange={(v) => api.move(c.id, Number(v), VIA)} />,
      ice: c.ice ? <span className="text-sm tabular-nums">{nota(score, mode, locale)}</span> : null,
      decisao: null,
      who: task || c.stage > 0 ? <PeoplePicker members={scope.members} value={c.ownerId ? [c.ownerId] : []} multiple={false} need={c.stage === 1 && !c.ownerId} disabled={!c.canEdit} label={t('card.fields.owner')} onChange={(ids) => api.updateCard(c.id, { owner_id: ids[0] ?? null }, VIA)} /> : null,
      due: late && due ? (
        <span className="inline-flex h-7 items-center rounded-full bg-danger-100 px-2.5 text-xs font-medium text-danger-2">{t('list.lateOn', { date: fmt(due) })}</span>
      ) : (
        <span className="px-1 text-sm text-ink-3">{due ? fmt(due) : ''}</span>
      ),
      progresso: <span className="flex items-center gap-2 text-xs text-muted-foreground">{total ? <><Bar value={done} total={total} late={late} /> {t('list.of', { done, total })}</> : null}</span>,
      area: (
        <Select value={c.areaId ? String(c.areaId) : 'none'} onValueChange={(v) => api.updateCard(c.id, { area_id: v === 'none' ? null : v }, VIA)} disabled={!c.canEdit}>
          <SelectTrigger size="sm" className="h-8 w-full border-transparent bg-transparent text-xs hover:border-line-3" aria-label={t('card.fields.area')}>
            <SelectValue placeholder={areaName(ctx, c.areaId) || t('common.noArea')} />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="none">{t('common.noArea')}</SelectItem>
            {scope.areas.map((a) => (
              <SelectItem key={a.id} value={String(a.id)}>
                {a.name}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
      ),
      goal: c.stage > 0 ? <InlineText value={c.goal} disabled={!c.canEdit} label={t('card.fields.goal')} onSave={(v) => api.updateCard(c.id, { goal: v }, VIA)} /> : null,
    }
  }

  const solCells = (c: Card, s: Solution): Record<string, ReactNode> => {
    const scope = ctx.scopeOf(c)
    const mode = scope.iceMode
    const sc = solScore(s, mode)
    const editable = c.canEdit && c.stage < 3 && !s.done
    return {
      etapa: s.done ? (
        <Pill color="verde">{t('sol.done')}</Pill>
      ) : (
        <ColorSelect value={s.inUse ? 'uso' : 'fila'} color={s.inUse ? 'azul' : 'cinza'} plain={!s.inUse} options={[['uso', t('sol.inUse')], ['fila', t('sol.queued')]]} disabled={!editable} label={t('list.usageOf', { title: s.title })} onChange={(v) => (v === 'uso') !== s.inUse && api.toggle(s.id, 'in_use', VIA)} />
      ),
      ice: c.ice ? <button type="button" className="text-sm tabular-nums hover:underline" onClick={() => ctx.editSolution(c, s)}>{nota(sc, mode, locale)}</button> : null,
      decisao: !c.ice ? null : <Pill color={DECISION_COLOR[decision(sc, mode)]}>{t(`decisions.${decision(sc, mode)}`)}</Pill>,
      who: s.inUse || s.assigneeIds.length ? <PeoplePicker members={scope.members} value={s.assigneeIds} need={s.inUse && !s.done && !s.assigneeIds.length} disabled={!c.canEdit} onChange={(ids) => api.updateSolution(s.id, { assignee_ids: ids }, VIA)} /> : null,
      due:
        s.inUse || s.dueOn ? (
          <DateRange pill start={s.effectiveStart} end={s.effectiveDue} late={lateSol(c, s, ctx.today)} need={s.inUse && !s.done} name={t('list.datesOf', { title: s.title })} onChange={c.canEdit ? (a, b) => api.updateSolution(s.id, { starts_on: a, due_on: b }, VIA) : undefined} />
        ) : null,
      progresso: s.steps.length ? <span className="flex items-center gap-2 text-xs text-muted-foreground"><Bar value={s.steps.filter((x) => x.done).length} total={s.steps.length} /> {t('list.of', { done: s.steps.filter((x) => x.done).length, total: s.steps.length })}</span> : null,
      area: null,
      goal: null,
    }
  }

  // Uma linha de card com as soluções e, recuados, os cards filhos (em qualquer nível).
  const renderCard = (c: Card, depth: number): ReactNode => {
    const open = !closed[c.id]
    const cells = cardCells(c)
    const sorted = [...c.solutions].sort((a, b) => Number(b.inUse) - Number(a.inUse) || byRank(ctx.modeOf(c))(a, b))
    // Depois da Ideia, só as escolhidas; as outras ficam em "N não escolhidas".
    const fold = c.stage > 0 && sorted.some((s) => s.inUse)
    // Cards filhos logo abaixo das soluções, recuados (recolhem junto com o pai).
    const kids = childrenOf(cards, c.id)
    const sols = fold && !all[c.id] ? sorted.filter((s) => s.inUse) : sorted
    const hidden = sorted.length - sols.length
    return (
      <div key={c.id} className={depth ? 'border-t border-line/60' : 'border-b'}>
        <div className={cn('grid items-center gap-3 px-2 py-1.5 text-sm', depth ? 'bg-paper-2' : 'bg-paper-3')} style={grid}>
          <div className="flex min-w-0 items-center gap-1" style={{ paddingLeft: `${depth * 1.5}rem` }}>
            <button type="button" className="inline-flex size-7 shrink-0 items-center justify-center rounded-md hover:bg-paper-2" onClick={() => setClosed({ ...closed, [c.id]: open })} aria-expanded={open} aria-label={open ? t('list.collapse') : t('list.expand')}>
              {open ? <ChevronDown className="size-4" /> : <ChevronRight className="size-4" />}
            </button>
            <button type="button" className="truncate text-left font-semibold hover:underline" onClick={() => ctx.openCard(c.id)}>
              {c.title}
            </button>
            <BlockedBadge card={c} />
            {ctx.all && !depth && <span className="shrink-0 truncate text-xs text-muted-foreground">{ctx.scopeOf(c).name}</span>}
            {kids.length > 0 && <span className="shrink-0 font-mono text-xs text-muted-foreground" aria-label={t('n.children', { count: kids.length })}>{kids.length}</span>}
            {c.canEdit && c.stage < 3 && (
              <button type="button" className="inline-flex size-7 shrink-0 items-center justify-center rounded-md text-brand hover:bg-brand-50" onClick={() => ctx.quickCard(c.id, true)} aria-label={c.stage === 0 ? t('sol.newIdea') : t('sol.newSolution')}>
                <Plus className="size-4" />
              </button>
            )}
          </div>
          {cols.map((k) => <span key={k} className="min-w-0">{cells[k]}</span>)}
        </div>
        {open && (
          <>
            {sols.map((s) => {
              const sc = solCells(c, s)
              return (
                <div key={s.id} className="grid items-center gap-3 border-t border-line/60 px-2 py-1 text-sm" style={grid}>
                  <button type="button" onClick={() => ctx.editSolution(c, s)} style={{ paddingLeft: `${2.25 + depth * 1.5}rem` }} className={cn('truncate text-left hover:underline', s.done && 'text-muted-foreground', !s.inUse && 'text-muted-foreground')}>
                    {s.title}
                  </button>
                  {cols.map((k) => <span key={k} className="min-w-0">{sc[k]}</span>)}
                </div>
              )
            })}
            {hidden > 0 && (
              <button type="button" className="block w-full border-t border-line/60 py-1.5 pl-11 text-left text-sm text-muted-foreground hover:text-ink" onClick={() => setAll({ ...all, [c.id]: true })}>
                {t('n.notChosen', { count: hidden })}
              </button>
            )}
            {kids.map((k) => renderCard(k, depth + 1))}
          </>
        )}
      </div>
    )
  }
  const roots = rootsOf(cards)

  return (
    <div className="-mx-4 overflow-x-auto px-4 md:-mx-6 md:px-6">
      <div className="min-w-[1100px] border-t">
        <div className="grid items-center gap-3 border-b px-2 py-2 text-xs text-muted-foreground" style={grid}>
          <span>{t('list.columns.problem')}</span>
          {cols.map((c) => <span key={c} className="truncate">{columnName(ctx.i18n, ctx.project, c)}</span>)}
        </div>
        {/* Ordem do design: o que está andando primeiro. */}
        {[2, 1, 0, 3, 4].map((i) => {
          const list = roots.filter((c) => c.stage === i).sort(byCardRank(ctx.modeOf))
          if (!list.length) return null
          const color = COLORS[stageColor(i)]
          return (
            <section key={i} aria-label={ctx.stage(i)}>
              {/* Grupo da etapa: etiqueta na cor dela e linha da mesma cor, como no design. */}
              <div className="flex items-center gap-2 border-b-2 px-1 pt-5 pb-2" style={{ borderColor: color.dot }}>
                <h2 className="inline-flex h-7 items-center rounded-full px-3 text-[13px] font-semibold" style={{ background: color.bg, color: color.fg }}>{ctx.stage(i)}</h2>
                <span className="font-mono text-xs text-muted-foreground">{list.length}</span>
              </div>
              {list.map((c) => renderCard(c, 0))}
            </section>
          )
        })}
      </div>
    </div>
  )
}
