import { useEffect, useState } from 'react'
import { Plus, Trash2, X } from 'lucide-react'
import type { Card, Solution } from '@/types'
import { api } from '@/lib/actions'
import { iceScore, nota, priority } from '@/lib/rumo'
import { cn } from '@/lib/utils'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Checkbox } from '@/components/ui/checkbox'
import { DateRange } from './bits'
import { PeoplePicker } from './person'
import { useProject } from './context'

type StepDraft = { id?: number; title: string; done: boolean; starts_on: string | null; due_on: string | null; assignee_ids: number[]; _destroy?: boolean }

type Draft = {
  title: string
  ice: [number, number, number]
  evidence: string
  in_use: boolean
  starts_on: string | null
  due_on: string | null
  assignee_ids: number[]
  ready_criteria: string
  fallback_plan: string
  steps: StepDraft[]
}

const fromSolution = (s?: Solution | null): Draft => ({
  title: s?.title ?? '',
  ice: s?.ice ?? [0, 0, 0],
  evidence: s?.evidence ?? '',
  in_use: s?.inUse ?? false,
  starts_on: s?.startsOn ?? null,
  due_on: s?.dueOn ?? null,
  assignee_ids: s?.assigneeIds ?? [],
  ready_criteria: s?.readyCriteria ?? '',
  fallback_plan: s?.fallbackPlan ?? '',
  steps: (s?.steps ?? []).map((st) => ({ id: st.id, title: st.title, done: st.done, starts_on: st.startsOn, due_on: st.dueOn, assignee_ids: st.assigneeIds })),
})

const meaningIdx = (v: number) => (v <= 3 ? 0 : v <= 7 ? 1 : 2)

type Props = { card: Card | null; solution: Solution | null; open: boolean; onClose: () => void }

// Criar e editar ideias (etapa Ideia) e soluções (Planejamento em diante).
export function SolutionEditor({ card, solution, open, onClose }: Props) {
  const ctx = useProject()
  const [d, setD] = useState<Draft>(fromSolution(solution))
  const [more, setMore] = useState(false)
  const [confirming, setConfirming] = useState(false)
  useEffect(() => {
    setD(fromSolution(solution))
    setMore(!!(solution?.evidence || solution?.readyCriteria || solution?.fallbackPlan))
    setConfirming(false)
  }, [solution, open])
  if (!card) return null

  const mode = ctx.project.iceMode
  const isIdea = card.stage === 0 && !d.in_use
  const planned = card.stage > 0 || d.in_use
  const editable = card.canEdit && card.stage < 3
  const score = iceScore(d.ice, mode)
  const noun = isIdea ? 'ideia' : 'solução'
  const need = card.stage === 2 && d.in_use
  const lacks = [!d.title.trim() && 'nome', need && !d.assignee_ids.length && 'responsável', need && !d.due_on && !d.steps.some((s) => s.due_on) && 'prazo'].filter(Boolean) as string[]
  const set = (patch: Partial<Draft>) => setD({ ...d, ...patch })
  const setStep = (i: number, patch: Partial<StepDraft>) => set({ steps: d.steps.map((s, j) => (j === i ? { ...s, ...patch } : s)) })

  const save = () => {
    const payload = {
      title: d.title,
      impact: d.ice[0],
      confidence: d.ice[1],
      ease: d.ice[2],
      evidence: d.evidence,
      in_use: d.in_use,
      starts_on: d.starts_on,
      due_on: d.due_on,
      assignee_ids: d.assignee_ids,
      ready_criteria: d.ready_criteria,
      fallback_plan: d.fallback_plan,
      steps_attributes: d.steps.map((s, i) => ({ ...s, position: i })),
    }
    if (solution) api.updateSolution(solution.id, payload, ctx.via, onClose)
    else api.createSolution(card.id, payload, ctx.via, onClose)
  }

  return (
    <Dialog open={open} onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="max-h-[92vh] overflow-y-auto bg-paper-3 sm:max-w-[640px]">
        <DialogHeader>
          <DialogTitle>{solution ? (editable ? `Editar ${noun}` : noun[0].toUpperCase() + noun.slice(1)) : `Nova ${noun}`}</DialogTitle>
          <DialogDescription className="truncate">{card.title}</DialogDescription>
        </DialogHeader>

        <fieldset disabled={!editable} className="grid gap-5">
          <div className="grid gap-1.5">
            <Label htmlFor="sol-title">{isIdea ? 'Ideia' : 'Solução'}</Label>
            <Input id="sol-title" autoFocus placeholder="Comece com um verbo" value={d.title} onChange={(e) => set({ title: e.target.value })} />
          </div>

          <div className="grid gap-3">
            <div className="flex items-baseline justify-between">
              <span className="text-sm font-medium">Nota ICE</span>
              <span className="text-sm">
                <span className="font-semibold tabular-nums">{nota(score, mode)}</span>
                <span className="ml-2 text-muted-foreground">{priority(score, mode)}</span>
              </span>
            </div>
            {ctx.criteria.map(([name, meanings], i) => (
              <div key={name} className="grid gap-1.5" role="radiogroup" aria-label={name}>
                <div className="flex items-baseline justify-between gap-2 text-xs">
                  <span className="font-medium text-ink-3">{name}</span>
                  <span className="truncate text-muted-foreground">{d.ice[i] ? meanings[meaningIdx(d.ice[i])] : 'Sem nota'}</span>
                </div>
                <div className="grid grid-cols-10 gap-1">
                  {Array.from({ length: 10 }, (_, k) => k + 1).map((v) => (
                    <button
                      key={v}
                      type="button"
                      role="radio"
                      aria-checked={d.ice[i] === v}
                      aria-label={`${name} ${v}`}
                      onClick={() => {
                        const ice = [...d.ice] as Draft['ice']
                        ice[i] = ice[i] === v ? 0 : v
                        set({ ice })
                      }}
                      className={cn('h-9 rounded-md border text-xs tabular-nums', d.ice[i] === v ? 'border-ink bg-ink text-paper' : d.ice[i] > v ? 'border-paper-4 bg-paper-4' : 'border-line-3 bg-paper hover:bg-paper-2')}
                    >
                      {v}
                    </button>
                  ))}
                </div>
              </div>
            ))}
          </div>

          {card.stage < 3 && (
            <div className="flex items-center gap-2">
              <Checkbox id="sol-use" checked={d.in_use} onCheckedChange={(v) => set({ in_use: v === true })} />
              <Label htmlFor="sol-use">Usar esta {noun}</Label>
            </div>
          )}

          {planned && (
            <div className="grid gap-3 rounded-lg border border-line bg-paper p-3">
              <div className="flex flex-wrap items-center gap-3">
                <span className="text-sm font-medium">Responsáveis</span>
                <PeoplePicker members={ctx.project.members} value={d.assignee_ids} onChange={(ids) => set({ assignee_ids: ids })} need={need} disabled={!editable} />
                <span className="ml-auto" />
                <DateRange start={d.starts_on} end={d.due_on} need={need && !d.steps.some((s) => s.due_on)} onChange={editable ? (a, b) => set({ starts_on: a, due_on: b }) : undefined} />
              </div>
              <div className="grid gap-2">
                <span className="text-xs text-muted-foreground">Passos {d.steps.length ? '' : '(opcional: sem data própria, a solução usa o período dos passos)'}</span>
                {d.steps.map((st, i) =>
                  st._destroy ? null : (
                    <div key={st.id ?? `n${i}`} className="flex flex-wrap items-center gap-2">
                      <Checkbox checked={st.done} onCheckedChange={(v) => setStep(i, { done: v === true })} aria-label={`Concluir ${st.title || 'passo'}`} />
                      <Input className="h-9 min-w-[160px] flex-1" placeholder="Passo" value={st.title} onChange={(e) => setStep(i, { title: e.target.value })} aria-label={`Passo ${i + 1}`} />
                      <PeoplePicker members={ctx.project.members} value={st.assignee_ids} onChange={(ids) => setStep(i, { assignee_ids: ids })} disabled={!editable} />
                      <DateRange start={st.starts_on} end={st.due_on} onChange={editable ? (a, b) => setStep(i, { starts_on: a, due_on: b }) : undefined} />
                      <Button type="button" variant="ghost" size="icon-sm" aria-label="Remover passo" onClick={() => (st.id ? setStep(i, { _destroy: true }) : set({ steps: d.steps.filter((_, j) => j !== i) }))}>
                        <X />
                      </Button>
                    </div>
                  ),
                )}
                <div>
                  <Button type="button" variant="ghost" size="sm" onClick={() => set({ steps: [...d.steps, { title: '', done: false, starts_on: null, due_on: null, assignee_ids: [] }] })}>
                    <Plus /> Adicionar passo
                  </Button>
                </div>
              </div>
            </div>
          )}

          <button type="button" className="justify-self-start text-sm text-muted-foreground underline-offset-2 hover:underline" onClick={() => setMore(!more)}>
            {more ? 'Menos detalhes' : 'Evidência, pronto quando e plano B'}
          </button>
          {more && (
            <div className="grid gap-3">
              <div className="grid gap-1.5">
                <Label htmlFor="sol-ev">Evidência</Label>
                <Input id="sol-ev" placeholder="Em uma frase" value={d.evidence} onChange={(e) => set({ evidence: e.target.value })} />
              </div>
              {planned && (
                <>
                  <div className="grid gap-1.5">
                    <Label htmlFor="sol-ready">Pronto quando</Label>
                    <Input id="sol-ready" value={d.ready_criteria} onChange={(e) => set({ ready_criteria: e.target.value })} />
                  </div>
                  <div className="grid gap-1.5">
                    <Label htmlFor="sol-plan">Se travar</Label>
                    <Input id="sol-plan" placeholder="Plano B" value={d.fallback_plan} onChange={(e) => set({ fallback_plan: e.target.value })} />
                  </div>
                </>
              )}
            </div>
          )}
        </fieldset>

        {editable && (
          <DialogFooter className="items-center gap-2 sm:justify-between">
            {solution ? (
              <Button
                variant={confirming ? 'destructive' : 'ghost'}
                className={confirming ? '' : 'text-terra-2'}
                onClick={() => {
                  if (!confirming) return setConfirming(true)
                  api.removeSolution(solution.id, ctx.via)
                  onClose()
                }}
              >
                <Trash2 /> {confirming ? 'Confirmar remoção' : 'Remover'}
              </Button>
            ) : (
              <span />
            )}
            <div className="flex items-center gap-2">
              {lacks.length > 0 && <span role="status" className="text-xs text-terra-2">Falta: {lacks.join(', ')}</span>}
              <Button variant="ghost" onClick={onClose}>
                Cancelar
              </Button>
              <Button onClick={save} disabled={!d.title.trim()}>
                Salvar
              </Button>
            </div>
          </DialogFooter>
        )}
      </DialogContent>
    </Dialog>
  )
}
