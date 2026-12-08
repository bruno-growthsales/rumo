import { useEffect, useState, type ReactNode } from 'react'
import { ChevronLeft, ChevronRight, History, MoreHorizontal, Plus, ShieldCheck, X } from 'lucide-react'
import type { Card, LogEntry } from '@/types'
import { api } from '@/lib/actions'
import { DECISION_COLOR, byRank, fmt, nota, priority, solScore } from '@/lib/rumo'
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
import { areaName, useProject } from './context'

type Props = { card: Card | null; history: LogEntry[]; siblings: Card[]; onClose: () => void }

const HINT: Record<string, string> = {
  pivot: 'Opcional: pra onde mudamos',
  kpi: 'Indicador, unidade e fonte',
  goal: 'Ex.: 85% ou mais',
  delivery: 'Link ou resumo',
  resultReal: 'Valor medido',
  learned: 'O que ficou dessa ação',
  impediments: 'Opcional',
  evidenceData: 'Opcional',
}

// Campo que salva ao sair (blur) ou com Enter, e só se mudou.
function TextField({ id, label, value, field, card, multiline, missing }: { id: string; label: string; value: string | null; field: string; card: Card; multiline?: boolean; missing?: boolean }) {
  const ctx = useProject()
  const [v, setV] = useState(value ?? '')
  useEffect(() => setV(value ?? ''), [value])
  const commit = () => v !== (value ?? '') && api.updateCard(card.id, { [field]: v }, ctx.via)
  const common = { id, value: v, disabled: !card.canEdit, placeholder: HINT[camel(field)] ?? '', onChange: (e: { target: { value: string } }) => setV(e.target.value), onBlur: commit, 'aria-invalid': missing || undefined }
  return (
    <div className="grid gap-1.5">
      <Label htmlFor={id} className={cn(missing && 'text-terra-2')}>
        {label}
      </Label>
      {multiline ? <Textarea rows={2} {...common} /> : <Input {...common} onKeyDown={(e) => e.key === 'Enter' && (e.target as HTMLInputElement).blur()} />}
    </div>
  )
}
const camel = (s: string) => s.replace(/_([a-z])/g, (_, c) => c.toUpperCase())

function Section({ title, current, children }: { title: string; current?: boolean; children: ReactNode }) {
  return (
    <section className={cn('grid gap-3 rounded-xl border p-4', current ? 'border-line-3 bg-paper-3' : 'border-line bg-paper')}>
      <h3 className={cn('text-xs font-semibold tracking-wide uppercase', current ? 'text-ink' : 'text-muted-foreground')}>{title}</h3>
      {children}
    </section>
  )
}

export function CardDrawer({ card, history, siblings, onClose }: Props) {
  const ctx = useProject()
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
  const sols = [...c.solutions].sort((a, b) => Number(b.inUse) - Number(a.inUse) || Number(a.done) - Number(b.done) || byRank(mode)(a, b))
  const noun = stage === 0 ? 'Ideias' : 'Soluções'
  const next = ctx.stageNames[stage + 1]
  const areaSelect = (field: 'area_id' | 'exec_area_id', value: number | null, label: string) => (
    <div className="grid gap-1.5">
      <Label className={cn(missField.has(field) && 'text-terra-2')}>{label}</Label>
      <Select value={value ? String(value) : ''} onValueChange={(v) => api.updateCard(c.id, { [field]: v }, ctx.via)} disabled={!c.canEdit}>
        <SelectTrigger className="w-full bg-paper-3" aria-label={label}>
          <SelectValue placeholder="Escolher área" />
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
      <SheetContent side="right" showCloseButton={false} className={cn('w-full gap-0 overflow-hidden bg-paper p-0 data-[side=right]:w-full data-[side=right]:sm:max-w-[720px]', hist && 'data-[side=right]:lg:max-w-[1060px]')}>
        <div className="flex h-full min-h-0">
          <div className="flex min-w-0 flex-1 flex-col">
            <div className="flex items-center gap-2 border-b px-4 py-3">
              <SheetDescription className="min-w-0 flex-1 truncate text-xs">
                {[areaName(ctx, c.areaId), canceled ? 'Cancelado' : ctx.stageNames[stage]].filter(Boolean).join(' · ')}
              </SheetDescription>
              <Button variant={hist ? 'default' : 'outline'} size="sm" onClick={() => setHist(!hist)} aria-pressed={hist}>
                <History /> Histórico
              </Button>
              {siblings.length > 1 && (
                <>
                  <Button variant="ghost" size="icon-sm" onClick={() => go(-1)} aria-label="Card anterior">
                    <ChevronLeft />
                  </Button>
                  <Button variant="ghost" size="icon-sm" onClick={() => go(1)} aria-label="Próximo card">
                    <ChevronRight />
                  </Button>
                </>
              )}
              {ctx.permission.canMove && (
                <DropdownMenu>
                  <DropdownMenuTrigger asChild>
                    <Button variant="ghost" size="icon-sm" aria-label="Mais ações">
                      <MoreHorizontal />
                    </Button>
                  </DropdownMenuTrigger>
                  <DropdownMenuContent align="end">
                    {!canceled &&
                      ctx.stageNames.slice(0, stage).map((n, i) => (
                        <DropdownMenuItem key={n} onSelect={() => api.move(c.id, i, ctx.via)}>
                          Voltar para {n}
                        </DropdownMenuItem>
                      ))}
                    {!canceled && stage > 0 && <DropdownMenuSeparator />}
                    {canceled ? (
                      <DropdownMenuItem onSelect={() => api.reopen(c.id, ctx.via)}>Reabrir como Ideia</DropdownMenuItem>
                    ) : (
                      stage < 4 && (
                        <DropdownMenuItem className="text-terra-2" onSelect={() => setCancelling(true)}>
                          Cancelar card
                        </DropdownMenuItem>
                      )
                    )}
                  </DropdownMenuContent>
                </DropdownMenu>
              )}
              <Button variant="ghost" size="icon-sm" onClick={onClose} aria-label="Fechar">
                <X />
              </Button>
            </div>

            <div className="flex gap-1 px-4 pt-3" aria-hidden="true">
              {ctx.stageNames.slice(0, 5).map((n, i) => (
                <span key={n} className={cn('h-1 flex-1 rounded-full', !canceled && i <= stage ? 'bg-ink' : 'bg-paper-4')} />
              ))}
            </div>

            <div className="min-h-0 flex-1 space-y-4 overflow-y-auto px-4 py-4">
              <SheetTitle className="text-xl leading-snug font-bold tracking-tight">{c.title}</SheetTitle>

              {cancelling && (
                <div className="grid gap-2 rounded-xl border border-terra-100 bg-terra-50 p-4">
                  <Label htmlFor="motivo">Por que cancelar?</Label>
                  <Input id="motivo" autoFocus value={reason} onChange={(e) => setReason(e.target.value)} placeholder="Em uma frase" />
                  <div className="flex gap-2">
                    <Button variant="destructive" onClick={() => api.cancel(c.id, reason, ctx.via)}>
                      Cancelar card
                    </Button>
                    <Button variant="ghost" onClick={() => setCancelling(false)}>
                      Voltar
                    </Button>
                  </div>
                </div>
              )}
              {canceled && (
                <p className="rounded-xl border bg-paper-2 p-4 text-sm text-ink-3">
                  Cancelado: {c.cancelReason}
                </p>
              )}

              {!canceled && stage < 4 && (
                <div className={cn('flex flex-wrap items-center gap-3 rounded-xl border p-3', miss.length ? 'border-line bg-paper-2' : 'border-ok-50 bg-ok-50')}>
                  <div className="min-w-0 flex-1 text-sm">
                    {miss.length ? (
                      <>
                        <span className="font-medium">Para ir para {next}, falta:</span>{' '}
                        <span className="text-ink-3">{miss.map((m) => m.label).join(', ')}.</span>
                      </>
                    ) : (
                      <span className="font-medium text-ok-fg">Pronto para {next}.</span>
                    )}
                  </div>
                  {ctx.permission.canMove && (
                    <Button disabled={miss.length > 0} onClick={() => api.move(c.id, stage + 1, ctx.via)}>
                      Mover para {next}
                    </Button>
                  )}
                </div>
              )}

              <section className="grid gap-2">
                <div className="flex items-center justify-between">
                  <h3 className="text-sm font-semibold">{noun}</h3>
                  {c.canEdit && stage < 3 && (
                    <Button variant="outline" size="sm" onClick={() => ctx.editSolution(c, null)}>
                      <Plus /> {stage === 0 ? 'Nova ideia' : 'Nova solução'}
                    </Button>
                  )}
                </div>
                {sols.length === 0 && <p className="rounded-lg border border-dashed p-4 text-sm text-muted-foreground">Nenhuma ideia ainda. Anote as ideias e dê as notas ICE com o time.</p>}
                <ul className="divide-y rounded-xl border bg-paper-3">
                  {sols.map((s) => {
                    const sc = solScore(s, mode)
                    return (
                      <li key={s.id} className="flex items-center gap-3 px-3 py-2.5">
                        <span className="w-9 text-sm font-semibold tabular-nums">{nota(sc, mode)}</span>
                        <button type="button" onClick={() => ctx.editSolution(c, s)} className="min-w-0 flex-1 text-left">
                          <span className={cn('block truncate text-sm', s.done && 'line-through decoration-muted-2', !s.inUse && stage > 0 && 'text-muted-foreground')}>{s.title}</span>
                          <span className="block truncate text-xs text-muted-foreground">
                            {s.inUse ? (s.done ? 'Concluída' : s.blocked ? 'Travada' : 'Em uso') : 'Na fila'}
                            {s.effectiveDue ? ` · até ${fmt(s.effectiveDue)}` : ''}
                            {s.steps.length ? ` · ${s.steps.filter((x) => x.done).length}/${s.steps.length} passos` : ''}
                          </span>
                        </button>
                        <Pill color={DECISION_COLOR[priority(sc, mode)]} className="hidden sm:inline-flex">
                          {priority(sc, mode)}
                        </Pill>
                        {c.canEdit && stage < 3 && !s.done && (
                          <Button variant={s.inUse ? 'secondary' : 'outline'} size="sm" onClick={() => api.toggle(s.id, 'in_use', ctx.via)} aria-pressed={s.inUse}>
                            {s.inUse ? 'Em uso' : 'Usar'}
                          </Button>
                        )}
                      </li>
                    )
                  })}
                </ul>
              </section>

              <Section title="Problema" current={stage === 0}>
                <TextField id="f-title" label="Problema" field="title" value={c.title} card={c} missing={missField.has('title')} />
                <TextField id="f-impact" label="Impacto desejado" field="impact" value={c.impact} card={c} missing={missField.has('impact')} />
                {areaSelect('area_id', c.areaId, 'Área')}
              </Section>

              {stage >= 1 && (
                <Section title="Plano" current={stage === 1}>
                  <div className="grid gap-3 sm:grid-cols-2">
                    <div className="grid gap-1.5">
                      <Label className={cn(missField.has('owner_id') && 'text-terra-2')}>Responsável pelo card</Label>
                      <div className="flex h-9 items-center gap-2">
                        <PeoplePicker members={ctx.project.members} value={c.ownerId ? [c.ownerId] : []} multiple={false} need={missField.has('owner_id')} disabled={!c.canEdit} label="Responsável pelo card" onChange={(ids) => api.updateCard(c.id, { owner_id: ids[0] ?? null }, ctx.via)} />
                        <span className="text-sm text-ink-3">{c.ownerId ? ctx.members.get(c.ownerId)?.name : 'Uma pessoa'}</span>
                      </div>
                    </div>
                    {areaSelect('exec_area_id', c.execAreaId, 'Área que executa')}
                  </div>
                  <TextField id="f-kpi" label="KPI" field="kpi" value={c.kpi} card={c} missing={missField.has('kpi')} />
                  <div className="grid gap-3 sm:grid-cols-2">
                    <TextField id="f-goal" label="Meta" field="goal" value={c.goal} card={c} missing={missField.has('goal')} />
                    <div className="grid gap-1.5">
                      <Label className={cn((missField.has('measure_start') || missField.has('measure_end')) && 'text-terra-2')}>Medição</Label>
                      <div className="flex h-9 items-center">
                        <DateRange name="Medição" start={c.measureStart} end={c.measureEnd} need={missField.has('measure_end')} onChange={c.canEdit ? (a, b) => api.updateCard(c.id, { measure_start: a, measure_end: b }, ctx.via) : undefined} />
                      </div>
                    </div>
                  </div>
                  <TextField id="f-pivot" label="Se não bater a meta" field="pivot" value={c.pivot} card={c} />
                </Section>
              )}

              {stage >= 2 && (
                <Section title="Execução" current={stage === 2}>
                  <TextField id="f-imp" label="Impedimentos" field="impediments" value={c.impediments} card={c} multiline />
                  <TextField id="f-del" label="Entrega realizada" field="delivery" value={c.delivery} card={c} multiline missing={missField.has('delivery')} />
                </Section>
              )}

              {stage >= 3 && (
                <Section title="Resultado" current={stage === 3}>
                  <TextField id="f-data" label="Evidências" field="evidence_data" value={c.evidenceData} card={c} multiline />
                  <div className="grid gap-3 sm:grid-cols-2">
                    <TextField id="f-real" label="Resultado real" field="result_real" value={c.resultReal} card={c} missing={missField.has('result_real')} />
                    <div className="grid gap-1.5">
                      <span className={cn('text-sm font-medium', missField.has('hit') && 'text-terra-2')}>Atingimento</span>
                      <div className="flex gap-2" role="radiogroup" aria-label="Atingimento">
                        {['Atingiu', 'Não atingiu'].map((h) => (
                          <Button key={h} role="radio" aria-checked={c.hit === h} variant={c.hit === h ? 'default' : 'outline'} disabled={!c.canEdit} onClick={() => api.updateCard(c.id, { hit: c.hit === h ? '' : h }, ctx.via)}>
                            {h}
                          </Button>
                        ))}
                      </div>
                    </div>
                  </div>
                  <TextField id="f-learn" label="Aprendizado" field="learned" value={c.learned} card={c} multiline />
                </Section>
              )}
            </div>
          </div>

          {hist && (
            <aside className="historico absolute inset-0 z-10 flex w-full flex-col border-l bg-paper-2 lg:static lg:w-[340px]" aria-label="Histórico">
              <div className="flex items-center justify-between border-b px-4 py-3">
                <h3 className="text-sm font-semibold">Histórico</h3>
                <Button variant="ghost" size="icon-sm" onClick={() => setHist(false)} aria-label="Fechar histórico">
                  <X />
                </Button>
              </div>
              <p className="flex items-center gap-1.5 px-4 pt-3 text-xs text-muted-foreground">
                <ShieldCheck className="size-3.5" aria-hidden="true" /> Registros encadeados: não podem ser alterados.
              </p>
              <ol className="min-h-0 flex-1 space-y-3 overflow-y-auto p-4">
                {[...history].reverse().map((e) => (
                  <li key={e.seq} className="text-xs">
                    <div className="flex justify-between gap-2 text-muted-foreground">
                      <span className="truncate">{e.by}{e.via ? ` · ${e.via}` : ''}</span>
                      <time dateTime={e.at} className="shrink-0">{fmt(e.at)}, {e.at.slice(11, 16)}</time>
                    </div>
                    <p className="mt-0.5 text-ink">
                      <span className="font-medium">{e.what}</span>
                      {e.from ? <span className="text-ink-3"> · {e.from} → </span> : e.to ? <span className="text-ink-3"> · </span> : null}
                      {e.to && <span className="text-ink-3">{e.to}</span>}
                    </p>
                  </li>
                ))}
                {!history.length && <li className="text-xs text-muted-foreground">Carregando…</li>}
              </ol>
            </aside>
          )}
        </div>
      </SheetContent>
    </Sheet>
  )
}
