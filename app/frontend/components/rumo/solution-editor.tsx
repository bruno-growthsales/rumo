import { useEffect, useState } from 'react'
import { Trash2 } from 'lucide-react'
import type { Card, Scores, Solution } from '@/types'
import { api } from '@/lib/actions'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { DateRange } from './bits'
import { PeoplePicker } from './person'
import { useProject } from './context'
import { ScoreFields, missingScores } from './ice'
import { RootCauseNote } from './root-cause'

type Draft = Scores & {
  title: string
  evidence: string
  starts_on: string | null
  due_on: string | null
  assignee_ids: number[]
  ready_criteria: string
  fallback_plan: string
}

const fromSolution = (s?: Solution | null): Draft => ({
  title: s?.title ?? '',
  ice: s?.ice ?? [0, 0, 0],
  reach: s?.reach ?? null,
  effort: s?.effort ?? null,
  urgency: s?.urgency ?? null,
  riskReduction: s?.riskReduction ?? null,
  moscow: s?.moscow ?? null,
  evidence: s?.evidence ?? '',
  starts_on: s?.startsOn ?? null,
  due_on: s?.dueOn ?? null,
  assignee_ids: s?.assigneeIds ?? [],
  ready_criteria: s?.readyCriteria ?? '',
  fallback_plan: s?.fallbackPlan ?? '',
})

type Props = { card: Card | null; solution: Solution | null; open: boolean; onClose: () => void }

// Criar e editar ideias. Responsáveis e datas são opcionais: vão para a subtarefa quando a ideia
// for usada. "Usar" (no rodapé) cria a subtarefa e tira a ideia da lista.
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

  // Priorização e pessoas do projeto do card (em "Todos os projetos" cada card tem o seu).
  const scope = ctx.scopeOf(card)
  const prio = scope.prio
  const ice = card.scored
  const used = !!solution?.inUse
  const editable = card.canEdit && !used
  const lacks = [
    !d.title.trim() && t('sol.missingName'),
    ice && missingScores(d, prio) && t(prio.method === 'moscow' ? 'sol.missingCategory' : 'sol.missingScores'),
    d.starts_on && d.due_on && d.due_on < d.starts_on && t('sol.badRange'),
  ].filter(Boolean) as string[]
  // Erro de datas impede salvar; o resto só avisa (a nota pode vir depois, com o time).
  const blocking = !d.title.trim() || lacks.includes(t('sol.badRange'))
  const set = (patch: Partial<Draft>) => setD({ ...d, ...patch })

  const save = () => {
    const payload = {
      title: d.title,
      impact: d.ice[0],
      confidence: d.ice[1],
      ease: d.ice[2],
      reach: d.reach,
      effort: d.effort,
      urgency: d.urgency,
      risk_reduction: d.riskReduction,
      moscow: d.moscow,
      evidence: d.evidence,
      starts_on: d.starts_on,
      due_on: d.due_on,
      assignee_ids: d.assignee_ids,
      ready_criteria: d.ready_criteria,
      fallback_plan: d.fallback_plan,
    }
    if (solution) api.updateSolution(solution.id, payload, ctx.via, onClose)
    else api.createSolution(card.id, payload, ctx.via, onClose)
  }

  return (
    <Dialog open={open} onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="max-h-[92vh] overflow-y-auto bg-paper-3 sm:max-w-[640px]">
        <DialogHeader>
          <DialogTitle>{solution ? (editable ? t('sol.editIdea') : t('sol.idea')) : t('sol.newIdea')}</DialogTitle>
          <DialogDescription className="truncate">{card.title}</DialogDescription>
        </DialogHeader>
        <RootCauseNote card={card} />

        <fieldset disabled={!editable} className="grid gap-5">
          <div className="grid gap-1.5">
            <Label htmlFor="sol-title">{t('sol.idea')}</Label>
            <Input id="sol-title" autoFocus placeholder={t('sol.titlePlaceholder')} value={d.title} onChange={(e) => set({ title: e.target.value })} />
          </div>

          {ice && (
            <div className="grid gap-2">
              <span className="text-sm font-medium">{t(`prioritization.score.${prio.method}`)}</span>
              <ScoreFields value={d} onChange={(v) => set({ ice: v.ice, reach: v.reach, effort: v.effort, urgency: v.urgency, riskReduction: v.riskReduction, moscow: v.moscow })} prio={prio} disabled={!editable} names={scope.iceNames} />
            </div>
          )}

          <div className="flex flex-wrap items-center gap-3 rounded-lg border border-line bg-paper p-3">
            <span className="text-sm font-medium">{t('sol.owners')}</span>
            <PeoplePicker members={scope.members} value={d.assignee_ids} onChange={(ids) => set({ assignee_ids: ids })} disabled={!editable} />
            <span className="ml-auto" />
            <DateRange start={d.starts_on} end={d.due_on} onChange={editable ? (a, b) => set({ starts_on: a, due_on: b }) : undefined} />
            <p className="basis-full text-xs text-muted-foreground">{t('sol.ownersHint')}</p>
          </div>

          <button type="button" className="justify-self-start text-sm text-muted-foreground underline-offset-2 hover:underline" onClick={() => setMore(!more)}>
            {more ? t('sol.less') : t('sol.more')}
          </button>
          {more && (
            <div className="grid gap-3">
              <div className="grid gap-1.5">
                <Label htmlFor="sol-ev">{t('sol.evidence')}</Label>
                <Input id="sol-ev" placeholder={t('sol.evidenceHint')} value={d.evidence} onChange={(e) => set({ evidence: e.target.value })} />
              </div>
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
              {solution && card.stage < 2 && scope.permission.canCreate && (
                <Button variant="outline" onClick={() => { api.useIdea(solution.id, ctx.via); onClose() }}>
                  {t('sol.use')}
                </Button>
              )}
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
