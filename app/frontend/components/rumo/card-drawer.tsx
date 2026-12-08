import { useEffect, useState, type ReactNode } from 'react'
import { ArrowDown, ArrowUp, ChevronLeft, ChevronRight, History, MoreHorizontal, Plus, ShieldCheck, Trash2, X } from 'lucide-react'
import type { Card, CardHistory } from '@/types'
import { api } from '@/lib/actions'
import { DECISION_COLOR, byRank, decision, nota, reqText, solScore } from '@/lib/rumo'
import type { Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'
import { Sheet, SheetContent, SheetDescription, SheetTitle } from '@/components/ui/sheet'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Textarea } from '@/components/ui/textarea'
import { Label } from '@/components/ui/label'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuSeparator, DropdownMenuTrigger } from '@/components/ui/dropdown-menu'
import { DateRange, Pill } from './bits'
import { PeoplePicker } from './person'
import { logText, viaText } from './log-text'
import { areaName, useProject } from './context'

type Props = { card: Card | null; history: CardHistory; siblings: Card[]; onClose: () => void }

// Campo que salva ao sair (blur) ou com Enter, e só se mudou.
function TextField({ id, label, hint, value, field, card, multiline, missing }: { id: string; label: string; hint?: string; value: string | null; field: string; card: Card; multiline?: boolean; missing?: boolean }) {
  const ctx = useProject()
  const [v, setV] = useState(value ?? '')
  useEffect(() => setV(value ?? ''), [value])
  const commit = () => v !== (value ?? '') && api.updateCard(card.id, { [field]: v }, ctx.via)
  const common = { id, value: v, disabled: !card.canEdit, placeholder: hint ?? '', onChange: (e: { target: { value: string } }) => setV(e.target.value), onBlur: commit, 'aria-invalid': missing || undefined }
  return (
    <div className="grid gap-1.5">
      <Label htmlFor={id} className={cn(missing && 'text-danger-2')}>
        {label}
      </Label>
      {multiline ? <Textarea rows={2} {...common} /> : <Input {...common} onKeyDown={(e) => e.key === 'Enter' && (e.target as HTMLInputElement).blur()} />}
    </div>
  )
}

function Section({ title, current, children }: { title: string; current?: boolean; children: ReactNode }) {
  return (
    <section className={cn('grid gap-3 rounded-xl border p-4', current ? 'border-line-3 bg-paper-3' : 'border-line bg-paper')}>
      <h3 className={cn('text-xs font-semibold tracking-wide uppercase', current ? 'text-ink' : 'text-muted-foreground')}>{title}</h3>
      {children}
    </section>
  )
}

function Comments({ card, history }: { card: Card; history: CardHistory }) {
  const ctx = useProject()
  const { t, fmt } = ctx.i18n
  const [body, setBody] = useState('')
  const canWrite = ctx.permission.role !== 'leitor'
  // Só nomes de quem é do projeto viram destaque; nomes longos primeiro.
  const names = ctx.project.members.map((m) => m.name.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).sort((a, b) => b.length - a.length)
  const mentionRe = new RegExp(`(@(?:${names.join('|') || '$^'}))`, 'giu')
  return (
    <section className="grid gap-3" aria-label={t('card.comments')}>
      <h3 className="text-sm font-semibold">{t('card.comments')}</h3>
      {history.comments.length === 0 && <p className="text-sm text-muted-foreground">{t('card.noComments')}</p>}
      <ul className="grid gap-3">
        {history.comments.map((c) => (
          <li key={c.id} className="rounded-lg border bg-paper-3 p-3">
            <div className="mb-1 flex items-center justify-between gap-2 text-xs text-muted-foreground">
              <span className="font-medium text-ink">{c.userName}</span>
              <span className="flex items-center gap-1">
                <time dateTime={c.at}>{fmt(c.at)}, {c.at.slice(11, 16)}</time>
                {c.mine && (
                  <Button variant="ghost" size="icon-xs" aria-label={t('card.deleteComment')} onClick={() => api.deleteComment(c.id)}>
                    <Trash2 />
                  </Button>
                )}
              </span>
            </div>
            <p className="text-sm whitespace-pre-wrap">
              {c.body.split(mentionRe).map((part, i) =>
                i % 2 === 1 ? (
                  <span key={i} className="rounded bg-brand-50 px-0.5 font-medium text-brand-2">{part}</span>
                ) : (
                  part
                ),
              )}
            </p>
          </li>
        ))}
      </ul>
      {canWrite && (
        <form
          className="grid gap-2"
          onSubmit={(e) => {
            e.preventDefault()
            if (body.trim()) api.comment(card.id, body, () => setBody(''))
          }}
        >
          <Textarea rows={2} value={body} onChange={(e) => setBody(e.target.value)} placeholder={t('card.commentHint')} aria-label={t('card.comments')} />
          <div className="flex flex-wrap items-center gap-1">
            {ctx.project.members.filter((m) => m.id !== ctx.meId).slice(0, 6).map((m) => (
              <button key={m.id} type="button" className="h-7 rounded-md border border-line-3 px-2 text-xs text-muted-foreground hover:bg-paper-2" onClick={() => setBody((b) => `${b}${b && !b.endsWith(' ') ? ' ' : ''}@${m.name} `)}>
                @{m.name}
              </button>
            ))}
            <Button type="submit" size="sm" className="ml-auto" disabled={!body.trim()}>
              {t('card.send')}
            </Button>
          </div>
        </form>
      )}
    </section>
  )
}

export function CardDrawer({ card, history, siblings, onClose }: Props) {
  const ctx = useProject()
  const { t, fmt, locale } = ctx.i18n
  const [hist, setHist] = useState(false)
  const [cancelling, setCancelling] = useState(false)
  const [reason, setReason] = useState('')
  useEffect(() => {
    setCancelling(false)
    setReason('')
  }, [card?.id])

  if (!card) return <Sheet open={false} />
  const mode = ctx.project.iceMode
  const c = card
  const stage = c.stage
  const canceled = stage === 5
  const miss = c.requirements.filter((r) => !r.ok)
  const missField = new Set(miss.map((r) => r.field).filter(Boolean))
  const at = siblings.findIndex((x) => x.id === c.id)
  const go = (n: number) => siblings.length > 1 && ctx.openCard(siblings[(at + n + siblings.length) % siblings.length].id)
  const sols = [...c.solutions].sort((a, b) => Number(b.inUse) - Number(a.inUse) || Number(a.done) - Number(b.done) || a.position - b.position || byRank(mode)(a, b))
  const next = ctx.stage(stage + 1)
  const moveSol = (id: number, dir: -1 | 1) => {
    const ids = sols.map((s) => s.id)
    const i = ids.indexOf(id)
    const j = i + dir
    if (j < 0 || j >= ids.length) return
    ;[ids[i], ids[j]] = [ids[j], ids[i]]
    api.reorderSolutions(c.id, ids, ctx.via)
  }
  const f = (k: string) => t(`card.fields.${k}` as Key)
  const areaSelect = (field: 'area_id' | 'exec_area_id', value: number | null, label: string) => (
    <div className="grid gap-1.5">
      <Label className={cn(missField.has(field) && 'text-danger-2')}>{label}</Label>
      <Select value={value ? String(value) : ''} onValueChange={(v) => api.updateCard(c.id, { [field]: v }, ctx.via)} disabled={!c.canEdit}>
        <SelectTrigger className="w-full bg-paper-3" aria-label={label}>
          <SelectValue placeholder={t('common.chooseArea')} />
        </SelectTrigger>
        <SelectContent>
          {ctx.project.areas.map((a) => (
            <SelectItem key={a.id} value={String(a.id)}>
              {a.name}
            </SelectItem>
          ))}
        </SelectContent>
      </Select>
    </div>
  )

  return (
    <Sheet open onOpenChange={(o) => !o && onClose()}>
      <SheetContent side="right" showCloseButton={false} onFocusOutside={(e) => e.preventDefault()} className={cn('w-full gap-0 overflow-hidden bg-paper p-0 data-[side=right]:w-full data-[side=right]:sm:max-w-[720px]', hist && 'data-[side=right]:lg:max-w-[1060px]')}>
        <div className="flex h-full min-h-0">
          <div className="flex min-w-0 flex-1 flex-col">
            <div className="flex items-center gap-2 border-b px-4 py-3">
              <SheetDescription className="min-w-0 flex-1 truncate text-xs">{[areaName(ctx, c.areaId), ctx.stage(stage)].filter(Boolean).join(' · ')}</SheetDescription>
              <Button variant={hist ? 'default' : 'outline'} size="sm" onClick={() => setHist(!hist)} aria-pressed={hist}>
                <History /> {t('card.history')}
              </Button>
              {siblings.length > 1 && (
                <>
                  <Button variant="ghost" size="icon-sm" onClick={() => go(-1)} aria-label={t('card.prev')}>
                    <ChevronLeft />
                  </Button>
                  <Button variant="ghost" size="icon-sm" onClick={() => go(1)} aria-label={t('card.next')}>
                    <ChevronRight />
                  </Button>
                </>
              )}
              {ctx.permission.canMove && (
                <DropdownMenu>
                  <DropdownMenuTrigger asChild>
                    <Button variant="ghost" size="icon-sm" aria-label={t('card.more')}>
                      <MoreHorizontal />
                    </Button>
                  </DropdownMenuTrigger>
                  <DropdownMenuContent align="end">
                    {!canceled &&
                      Array.from({ length: stage }, (_, i) => (
                        <DropdownMenuItem key={i} onSelect={() => api.move(c.id, i, ctx.via)}>
                          {t('card.backTo', { stage: ctx.stage(i) })}
                        </DropdownMenuItem>
                      ))}
                    {!canceled && stage > 0 && <DropdownMenuSeparator />}
                    {canceled ? (
                      <DropdownMenuItem onSelect={() => api.reopen(c.id, ctx.via)}>{t('card.reopen')}</DropdownMenuItem>
                    ) : (
                      stage < 4 && (
                        <DropdownMenuItem className="text-danger-2" onSelect={() => setCancelling(true)}>
                          {t('card.cancel')}
                        </DropdownMenuItem>
                      )
                    )}
                  </DropdownMenuContent>
                </DropdownMenu>
              )}
              <Button variant="ghost" size="icon-sm" onClick={onClose} aria-label={t('common.close')}>
                <X />
              </Button>
            </div>

            <div className="flex gap-1 px-4 pt-3" aria-hidden="true">
              {[0, 1, 2, 3, 4].map((i) => (
                <span key={i} className={cn('h-1 flex-1 rounded-full', !canceled && i <= stage ? 'bg-ink' : 'bg-paper-4')} />
              ))}
            </div>

            <div className="min-h-0 flex-1 space-y-4 overflow-y-auto px-4 py-4">
              <SheetTitle className="text-xl leading-snug font-bold tracking-tight">{c.title}</SheetTitle>

              {cancelling && (
                <div className="grid gap-2 rounded-xl border border-danger-100 bg-danger-50 p-4">
                  <Label htmlFor="motivo">{t('card.whyCancel')}</Label>
                  <Input id="motivo" autoFocus value={reason} onChange={(e) => setReason(e.target.value)} placeholder={t('card.reasonHint')} />
                  <div className="flex gap-2">
                    <Button variant="destructive" onClick={() => api.cancel(c.id, reason, ctx.via)}>
                      {t('card.cancel')}
                    </Button>
                    <Button variant="ghost" onClick={() => setCancelling(false)}>
                      {t('common.back')}
                    </Button>
                  </div>
                </div>
              )}
              {canceled && <p className="rounded-xl border bg-paper-2 p-4 text-sm text-ink-3">{t('card.canceled', { reason: c.cancelReason })}</p>}

              {!canceled && stage < 4 && (
                <div className={cn('flex flex-wrap items-center gap-3 rounded-xl border p-3', miss.length ? 'border-line bg-paper-2' : 'border-ok-50 bg-ok-50')}>
                  <div className="min-w-0 flex-1 text-sm">
                    {miss.length ? (
                      <>
                        <span className="font-medium">{t('card.toGo', { stage: next })}</span> <span className="text-ink-3">{miss.map((m) => reqText(ctx.i18n, m)).join(', ')}.</span>
                      </>
                    ) : (
                      <span className="font-medium text-ok-fg">{t('card.ready', { stage: next })}</span>
                    )}
                  </div>
                  {ctx.permission.canMove && (
                    <Button disabled={miss.length > 0} onClick={() => api.move(c.id, stage + 1, ctx.via)}>
                      {t('card.moveTo', { stage: next })}
                    </Button>
                  )}
                </div>
              )}

              <section className="grid gap-2">
                <div className="flex items-center justify-between">
                  <h3 className="text-sm font-semibold">{stage === 0 ? t('card.ideas') : t('card.solutions')}</h3>
                  {c.canEdit && stage < 3 && (
                    <Button variant="outline" size="sm" onClick={() => ctx.editSolution(c, null)}>
                      <Plus /> {stage === 0 ? t('sol.newIdea') : t('sol.newSolution')}
                    </Button>
                  )}
                </div>
                {sols.length === 0 && <p className="rounded-lg border border-dashed p-4 text-sm text-muted-foreground">{t('card.noIdeas')}</p>}
                {sols.length > 0 && (
                  <ul className="divide-y rounded-xl border bg-paper-3">
                    {sols.map((s, i) => {
                      const sc = solScore(s, mode)
                      const d = decision(sc, mode)
                      return (
                        <li key={s.id} className="flex items-center gap-2 px-3 py-2.5">
                          <span className="w-9 text-sm font-semibold tabular-nums">{nota(sc, mode, locale)}</span>
                          <button type="button" onClick={() => ctx.editSolution(c, s)} className="min-w-0 flex-1 text-left">
                            <span className={cn('block truncate text-sm', s.done && 'line-through decoration-muted-2', !s.inUse && stage > 0 && 'text-muted-foreground')}>{s.title}</span>
                            <span className="block truncate text-xs text-muted-foreground">
                              {s.inUse ? (s.done ? t('sol.done') : s.blocked ? t('sol.blocked') : t('sol.inUse')) : t('sol.queued')}
                              {s.effectiveDue ? ` · ${t('sol.until', { date: fmt(s.effectiveDue) })}` : ''}
                              {s.steps.length ? ` · ${t('sol.stepsDone', { done: s.steps.filter((x) => x.done).length, count: s.steps.length })}` : ''}
                            </span>
                          </button>
                          <Pill color={DECISION_COLOR[d]} className="hidden sm:inline-flex">{t(`decisions.${d}`)}</Pill>
                          {c.canEdit && sols.length > 1 && (
                            <span className="hidden flex-col sm:flex">
                              <Button variant="ghost" size="icon-xs" disabled={i === 0} aria-label={t('sol.moveUp')} onClick={() => moveSol(s.id, -1)}>
                                <ArrowUp />
                              </Button>
                              <Button variant="ghost" size="icon-xs" disabled={i === sols.length - 1} aria-label={t('sol.moveDown')} onClick={() => moveSol(s.id, 1)}>
                                <ArrowDown />
                              </Button>
                            </span>
                          )}
                          {c.canEdit && stage < 3 && !s.done && (
                            <Button variant={s.inUse ? 'secondary' : 'outline'} size="sm" onClick={() => api.toggle(s.id, 'in_use', ctx.via)} aria-pressed={s.inUse}>
                              {s.inUse ? t('sol.inUse') : t('sol.use')}
                            </Button>
                          )}
                        </li>
                      )
                    })}
                  </ul>
                )}
              </section>

              <Section title={t('card.sections.problem')} current={stage === 0}>
                <TextField id="f-title" label={f('title')} field="title" value={c.title} card={c} missing={missField.has('title')} />
                <TextField id="f-impact" label={f('impact')} field="impact" value={c.impact} card={c} missing={missField.has('impact')} />
                {areaSelect('area_id', c.areaId, f('area'))}
              </Section>

              {stage >= 1 && (
                <Section title={t('card.sections.plan')} current={stage === 1}>
                  <div className="grid gap-3 sm:grid-cols-2">
                    <div className="grid gap-1.5">
                      <Label className={cn(missField.has('owner_id') && 'text-danger-2')}>{f('owner')}</Label>
                      <div className="flex h-9 items-center gap-2">
                        <PeoplePicker members={ctx.project.members} value={c.ownerId ? [c.ownerId] : []} multiple={false} need={missField.has('owner_id')} disabled={!c.canEdit} label={f('owner')} onChange={(ids) => api.updateCard(c.id, { owner_id: ids[0] ?? null }, ctx.via)} />
                        <span className="text-sm text-ink-3">{c.ownerId ? ctx.members.get(c.ownerId)?.name : f('ownerHint')}</span>
                      </div>
                    </div>
                    {areaSelect('exec_area_id', c.execAreaId, f('exec'))}
                  </div>
                  <TextField id="f-kpi" label={f('kpi')} hint={f('kpiHint')} field="kpi" value={c.kpi} card={c} missing={missField.has('kpi')} />
                  <div className="grid gap-3 sm:grid-cols-2">
                    <TextField id="f-goal" label={f('goal')} hint={f('goalHint')} field="goal" value={c.goal} card={c} missing={missField.has('goal')} />
                    <div className="grid gap-1.5">
                      <Label className={cn((missField.has('measure_start') || missField.has('measure_end')) && 'text-danger-2')}>{f('measure')}</Label>
                      <div className="flex h-9 items-center">
                        <DateRange name={f('measure')} start={c.measureStart} end={c.measureEnd} need={missField.has('measure_end')} onChange={c.canEdit ? (a, b) => api.updateCard(c.id, { measure_start: a, measure_end: b }, ctx.via) : undefined} />
                      </div>
                    </div>
                  </div>
                  <TextField id="f-pivot" label={f('pivot')} hint={f('pivotHint')} field="pivot" value={c.pivot} card={c} />
                </Section>
              )}

              {stage >= 2 && (
                <Section title={t('card.sections.execution')} current={stage === 2}>
                  <TextField id="f-imp" label={f('impediments')} hint={t('common.optional')} field="impediments" value={c.impediments} card={c} multiline />
                  <TextField id="f-del" label={f('delivery')} hint={f('deliveryHint')} field="delivery" value={c.delivery} card={c} multiline missing={missField.has('delivery')} />
                </Section>
              )}

              {stage >= 3 && (
                <Section title={t('card.sections.result')} current={stage === 3}>
                  <TextField id="f-data" label={f('evidence')} hint={t('common.optional')} field="evidence_data" value={c.evidenceData} card={c} multiline />
                  <div className="grid gap-3 sm:grid-cols-2">
                    <TextField id="f-real" label={f('real')} hint={f('realHint')} field="result_real" value={c.resultReal} card={c} missing={missField.has('result_real')} />
                    <div className="grid gap-1.5">
                      <span className={cn('text-sm font-medium', missField.has('hit') && 'text-danger-2')}>{f('hit')}</span>
                      <div className="flex flex-wrap gap-2" role="radiogroup" aria-label={f('hit')}>
                        {(['hit', 'missed'] as const).map((h) => (
                          <Button key={h} role="radio" aria-checked={c.hit === h} variant={c.hit === h ? 'default' : 'outline'} disabled={!c.canEdit} onClick={() => api.updateCard(c.id, { hit: c.hit === h ? '' : h }, ctx.via)}>
                            {t(`hits.${h}`)}
                          </Button>
                        ))}
                      </div>
                    </div>
                  </div>
                  <TextField id="f-learn" label={f('learned')} hint={f('learnedHint')} field="learned" value={c.learned} card={c} multiline />
                </Section>
              )}

              <Comments card={c} history={history} />
            </div>
          </div>

          {hist && (
            <aside className="absolute inset-0 z-10 flex w-full flex-col border-l bg-paper-2 lg:static lg:w-[340px]" aria-label={t('card.history')}>
              <div className="flex items-center justify-between border-b px-4 py-3">
                <h3 className="text-sm font-semibold">{t('card.history')}</h3>
                <Button variant="ghost" size="icon-sm" onClick={() => setHist(false)} aria-label={t('common.close')}>
                  <X />
                </Button>
              </div>
              <p className="flex items-center gap-1.5 px-4 pt-3 text-xs text-muted-foreground">
                <ShieldCheck className="size-3.5" aria-hidden="true" /> {t('card.chained')}
              </p>
              <ol className="min-h-0 flex-1 space-y-3 overflow-y-auto p-4">
                {[...history.logs].reverse().map((e) => {
                  const x = logText(ctx.i18n, e, ctx.stage)
                  return (
                    <li key={e.seq} className="text-xs">
                      <div className="flex justify-between gap-2 text-muted-foreground">
                        <span className="truncate">{e.by} · {viaText(ctx.i18n, e.via)}</span>
                        <time dateTime={e.at} className="shrink-0">{fmt(e.at)}, {e.at.slice(11, 16)}</time>
                      </div>
                      <p className="mt-0.5 text-ink">
                        <span className="font-medium">{x.label}</span>
                        {x.from ? <span className="text-ink-3"> · {x.from} → </span> : x.to ? <span className="text-ink-3"> · </span> : null}
                        {x.to && <span className="text-ink-3">{x.to}</span>}
                      </p>
                    </li>
                  )
                })}
                {!history.logs.length && <li className="text-xs text-muted-foreground">{t('common.loading')}</li>}
              </ol>
            </aside>
          )}
        </div>
      </SheetContent>
    </Sheet>
  )
}
