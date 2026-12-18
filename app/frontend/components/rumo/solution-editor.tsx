import { useEffect, useState } from 'react'
import { Plus, Trash2, X } from 'lucide-react'
import type { Card, Solution } from '@/types'
import { api } from '@/lib/actions'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Checkbox } from '@/components/ui/checkbox'
import { DateRange } from './bits'
import { PeoplePicker } from './person'
import { useProject } from './context'
import { IceSliders } from './ice'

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

type Props = { card: Card | null; solution: Solution | null; open: boolean; onClose: () => void }

// Criar e editar ideias (etapa Ideia) e soluções (Planejamento em diante).
export function SolutionEditor({ card, solution, open, onClose }: Props) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const [d, setD] = useState<Draft>(fromSolution(solution))
  const [more, setMore] = useState(false)
  const [confirming, setConfirming] = useState(false)
  useEffect(() => {
    setD(fromSolution(solution))
    setMore(!!(solution?.evidence || solution?.readyCriteria || solution?.fallbackPlan))
    setConfirming(false)
  }, [solution, open])
  if (!card) return null

  // Modo ICE e pessoas do projeto do card (em "Todos os projetos" cada card tem o seu).
  const scope = ctx.scopeOf(card)
  const mode = scope.iceMode
  const ice = card.ice
  // No modo tarefas é sempre subtarefa: em uso, com responsáveis e datas.
  const task = scope.flow === 'tasks'
  const isIdea = !task && card.stage === 0 && !d.in_use
  const planned = task || card.stage > 0 || d.in_use
  const editable = card.canEdit && card.stage < (task ? 4 : 3)
  // O Planejamento já pede responsável e prazo nas soluções em uso.
  const need = card.stage >= 1 && card.stage < 4 && d.in_use
  const live = d.steps.filter((x) => !x._destroy)
  const lacks = [
    !d.title.trim() && t('sol.missingName'),
    ice && d.ice.some((v) => !v) && t('sol.missingScores'),
    need && !d.assignee_ids.length && t('sol.missingOwner'),
    need && !d.due_on && !live.some((x) => x.due_on) && t('sol.missingDue'),
    d.starts_on && d.due_on && d.due_on < d.starts_on && t('sol.badRange'),
    live.some((x) => x.starts_on && x.due_on && x.due_on < x.starts_on) && t('sol.badStepRange'),
    d.due_on && live.some((x) => x.due_on && x.due_on > d.due_on!) && t('sol.stepAfterDue'),
  ].filter(Boolean) as string[]
  // Erro de datas impede salvar; o resto só avisa (a nota pode vir depois, com o time).
  const blocking = !d.title.trim() || lacks.some((x) => [t('sol.badRange'), t('sol.badStepRange'), t('sol.stepAfterDue')].includes(x))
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
          <DialogTitle>{task ? (solution ? t('card.fields.task') : t('sol.newSubtask')) : solution ? (editable ? t(isIdea ? 'sol.editIdea' : 'sol.editSolution') : t(isIdea ? 'sol.idea' : 'sol.solution')) : t(isIdea ? 'sol.newIdea' : 'sol.newSolution')}</DialogTitle>
          <DialogDescription className="truncate">{card.title}</DialogDescription>
        </DialogHeader>

        <fieldset disabled={!editable} className="grid gap-5">
          <div className="grid gap-1.5">
            <Label htmlFor="sol-title">{task ? t('card.fields.task') : t(isIdea ? 'sol.idea' : 'sol.solution')}</Label>
            <Input id="sol-title" autoFocus placeholder={t('sol.titlePlaceholder')} value={d.title} onChange={(e) => set({ title: e.target.value })} />
          </div>

          {ice && (
            <div className="grid gap-2">
              <span className="text-sm font-medium">{t('sol.iceScore')}</span>
              <IceSliders value={d.ice} onChange={(v) => set({ ice: v })} mode={mode} disabled={!editable} names={scope.iceNames} />
            </div>
          )}

          {card.stage < 3 && !task && (
            <div className="flex items-center gap-2">
              <Checkbox id="sol-use" checked={d.in_use} onCheckedChange={(v) => set({ in_use: v === true })} />
              <Label htmlFor="sol-use">{t(isIdea ? 'sol.useThis' : 'sol.useThisSolution')}</Label>
            </div>
          )}

          {planned && (
            <div className="grid gap-3 rounded-lg border border-line bg-paper p-3">
              <div className="flex flex-wrap items-center gap-3">
                <span className="text-sm font-medium">{t('sol.owners')}</span>
                <PeoplePicker members={scope.members} value={d.assignee_ids} onChange={(ids) => set({ assignee_ids: ids })} need={need} disabled={!editable} />
                <span className="ml-auto" />
                <DateRange start={d.starts_on} end={d.due_on} need={need && !d.steps.some((s) => s.due_on)} onChange={editable ? (a, b) => set({ starts_on: a, due_on: b }) : undefined} />
              </div>
              <div className="grid gap-2">
                <span className="text-xs text-muted-foreground">{t('sol.steps')} {d.steps.length ? '' : t('sol.stepsHint')}</span>
                {d.steps.map((st, i) =>
                  st._destroy ? null : (
                    <div key={st.id ?? `n${i}`} className="flex flex-wrap items-center gap-2">
                      <Checkbox checked={st.done} onCheckedChange={(v) => setStep(i, { done: v === true })} aria-label={t('sol.completeStep', { title: st.title || t('sol.step') })} />
                      <Input className="h-9 min-w-[160px] flex-1" placeholder={t('sol.step')} value={st.title} onChange={(e) => setStep(i, { title: e.target.value })} aria-label={t('sol.stepN', { n: i + 1 })} />
                      <PeoplePicker members={scope.members} value={st.assignee_ids} onChange={(ids) => setStep(i, { assignee_ids: ids })} disabled={!editable} />
                      <DateRange start={st.starts_on} end={st.due_on} onChange={editable ? (a, b) => setStep(i, { starts_on: a, due_on: b }) : undefined} />
                      <Button type="button" variant="ghost" size="icon-sm" aria-label={t('sol.removeStep')} onClick={() => (st.id ? setStep(i, { _destroy: true }) : set({ steps: d.steps.filter((_, j) => j !== i) }))}>
                        <X />
                      </Button>
                    </div>
                  ),
                )}
                <div>
                  <Button type="button" variant="ghost" size="sm" onClick={() => set({ steps: [...d.steps, { title: '', done: false, starts_on: null, due_on: null, assignee_ids: [] }] })}>
                    <Plus /> {t('sol.addStep')}
                  </Button>
                </div>
              </div>
            </div>
          )}

          <button type="button" className="justify-self-start text-sm text-muted-foreground underline-offset-2 hover:underline" onClick={() => setMore(!more)}>
            {more ? t('sol.less') : t('sol.more')}
          </button>
          {more && (
            <div className="grid gap-3">
              <div className="grid gap-1.5">
                <Label htmlFor="sol-ev">{t('sol.evidence')}</Label>
                <Input id="sol-ev" placeholder={t('sol.evidenceHint')} value={d.evidence} onChange={(e) => set({ evidence: e.target.value })} />
              </div>
              {planned && (
                <>
                  <div className="grid gap-1.5">
                    <Label htmlFor="sol-ready">{t('sol.ready')}</Label>
                    <Input id="sol-ready" value={d.ready_criteria} onChange={(e) => set({ ready_criteria: e.target.value })} />
                  </div>
                  <div className="grid gap-1.5">
                    <Label htmlFor="sol-plan">{t('sol.fallback')}</Label>
                    <Input id="sol-plan" placeholder={t('sol.fallbackHint')} value={d.fallback_plan} onChange={(e) => set({ fallback_plan: e.target.value })} />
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
                className={confirming ? '' : 'text-danger-2'}
                onClick={() => {
                  if (!confirming) return setConfirming(true)
                  api.removeSolution(solution.id, ctx.via)
                  onClose()
                }}
              >
                <Trash2 /> {confirming ? t('common.confirmRemove') : t('common.remove')}
              </Button>
            ) : (
              <span />
            )}
            <div className="flex items-center gap-2">
              {lacks.length > 0 && <span role="status" className="text-xs text-danger-2">{t('sol.missing', { list: lacks.join(', ') })}</span>}
              <Button variant="ghost" onClick={onClose}>
                {t('common.cancel')}
              </Button>
              <Button onClick={save} disabled={blocking}>
                {t('common.save')}
              </Button>
            </div>
          </DialogFooter>
        )}
      </DialogContent>
    </Dialog>
  )
}
