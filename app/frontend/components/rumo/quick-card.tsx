import { useEffect, useState } from 'react'
import { Info } from 'lucide-react'
import type { Card } from '@/types'
import { api } from '@/lib/actions'
import { byRank, decision, iceText, nota, pendings, reqText, solScore } from '@/lib/rumo'
import type { Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'
import { Dialog, DialogContent, DialogDescription, DialogTitle } from '@/components/ui/dialog'
import { Tooltip, TooltipContent, TooltipTrigger } from '@/components/ui/tooltip'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { IceSliders, type Ice } from './ice'
import { useProject } from './context'

const VIA = 'quick'
const EMPTY: { title: string; ice: Ice; evidence: string } = { title: '', ice: [0, 0, 0], evidence: '' }

// Abertura rápida do card (o "+" do quadro e da lista): anotar ideias com as
// notas ICE, escolher a que vai pra frente e avançar de etapa sem abrir o card inteiro.
export function QuickCard({ card, onClose }: { card: Card | null; onClose: () => void }) {
  const ctx = useProject()
  const { t, locale, fmt } = ctx.i18n
  const [draft, setDraft] = useState(EMPTY)
  const [showEvidence, setShowEvidence] = useState(false)
  const [saving, setSaving] = useState(false)
  useEffect(() => {
    setDraft(EMPTY)
    setShowEvidence(false)
  }, [card?.id])
  if (!card) return <Dialog open={false} />

  const c = card
  // Modo ICE e permissões do projeto do card.
  const scope = ctx.scopeOf(c)
  const mode = scope.iceMode
  const dirty = !!draft.title.trim() || draft.ice.some(Boolean) || !!draft.evidence.trim()
  const lacks = [!draft.title.trim() && t('sol.missingName'), draft.ice.some((v) => !v) && t('sol.missingScores')].filter(Boolean) as string[]
  const miss = c.requirements.filter((r) => !r.ok)
  const next = ctx.stage(c.stage + 1)
  const why = pendings([c], () => mode, ctx.today)[0]
  const sols = [...c.solutions].sort((a, b) => Number(b.inUse) - Number(a.inUse) || byRank(mode)(a, b))
  const canAdd = c.canEdit && c.stage < 3

  const save = () => {
    setSaving(true)
    api.createSolution(c.id, { title: draft.title, impact: draft.ice[0], confidence: draft.ice[1], ease: draft.ice[2], evidence: draft.evidence }, VIA, () => {
      setDraft(EMPTY)
      setShowEvidence(false)
    })
    // O retorno do servidor chega pelo Inertia; aqui só libera o botão.
    setTimeout(() => setSaving(false), 400)
  }

  return (
    <Dialog open onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="max-h-[92vh] gap-0 overflow-y-auto bg-paper p-0 sm:max-w-[720px]">
        <div className="px-6 pt-6 pb-4">
          {why && <p className="mb-1 text-sm text-brand">{t(`queue.why.${why.key}` as Key, { date: fmt(why.date) })}</p>}
          <DialogTitle className="text-xl leading-snug font-semibold">{c.title}</DialogTitle>
          <DialogDescription className="sr-only">{ctx.stage(c.stage)}</DialogDescription>
        </div>

        <section className="px-6">
          <h3 className="mb-3 text-base font-semibold">{c.stage === 0 ? t('card.ideas') : t('card.solutions')}</h3>
          {canAdd && (
            <div className="grid gap-4 rounded-xl border bg-paper-3 p-5">
              <div className="grid gap-1.5">
                <Label htmlFor="quick-title">{c.stage === 0 ? t('sol.newIdea') : t('sol.newSolution')}</Label>
                <Input id="quick-title" autoFocus placeholder={t('sol.titlePlaceholder')} value={draft.title} onChange={(e) => setDraft({ ...draft, title: e.target.value })} />
              </div>
              <IceSliders value={draft.ice} onChange={(ice) => setDraft({ ...draft, ice })} mode={mode} />
              {showEvidence ? (
                <div className="grid gap-1.5">
                  <Label htmlFor="quick-ev">{t('sol.evidence')}</Label>
                  <Input id="quick-ev" placeholder={t('sol.evidenceHint')} value={draft.evidence} onChange={(e) => setDraft({ ...draft, evidence: e.target.value })} />
                </div>
              ) : (
                <button type="button" className="justify-self-start text-sm text-muted-foreground hover:text-ink hover:underline" onClick={() => setShowEvidence(true)}>
                  {t('quick.evidence')}
                </button>
              )}
              <div className="flex flex-wrap items-center gap-3">
                <span className="min-w-0 flex-1 text-sm text-muted-foreground">{lacks.length ? t('quick.missing', { list: lacks.join(', ') }) : ''}</span>
                <Button variant="ghost" disabled={!dirty} onClick={() => setDraft(EMPTY)}>
                  {t('quick.discard')}
                </Button>
                <Button disabled={lacks.length > 0 || saving} onClick={save}>
                  {c.stage === 0 ? t('quick.saveIdea') : t('quick.saveSolution')}
                </Button>
              </div>
            </div>
          )}

          <ul className="divide-y">
            {sols.map((s) => {
              const sc = solScore(s, mode)
              const d = decision(sc, mode)
              return (
                <li key={s.id} className="flex items-center gap-4 py-3">
                  <span className={cn('w-14 shrink-0 font-editorial text-[32px] leading-none tabular-nums', !sc && 'text-muted-2')}>{nota(sc, mode, locale)}</span>
                  <button type="button" className="min-w-0 flex-1 text-left" onClick={() => ctx.editSolution(c, s)}>
                    <span className={cn('block truncate text-[15px] font-medium', s.done && 'line-through decoration-muted-2')}>{s.title}</span>
                    <span className="block truncate text-sm text-muted-foreground">{s.inUse ? (s.done ? t('sol.done') : t('sol.inUse')) : t(`decisions.${d}`)}</span>
                  </button>
                  {sc > 0 && (
                    <Tooltip>
                      <TooltipTrigger asChild>
                        <button type="button" className="inline-flex size-8 items-center justify-center rounded-full text-muted-foreground hover:text-ink" aria-label={iceText(s.ice, mode, locale)}>
                          <Info className="size-4" aria-hidden="true" />
                        </button>
                      </TooltipTrigger>
                      <TooltipContent>{iceText(s.ice, mode, locale)}{s.evidence ? ` · ${s.evidence}` : ''}</TooltipContent>
                    </Tooltip>
                  )}
                  {c.canEdit && c.stage < 3 && !s.done && (
                    <Button variant={s.inUse ? 'secondary' : 'outline'} size="sm" aria-pressed={s.inUse} onClick={() => api.toggle(s.id, 'in_use', VIA)}>
                      {s.inUse ? t('sol.inUse') : t('sol.use')}
                    </Button>
                  )}
                </li>
              )
            })}
          </ul>
        </section>

        <div className="mt-2 grid gap-3 border-t px-6 py-4">
          {(dirty || (c.stage < 4 && miss.length > 0)) && (
            <p className="text-sm text-muted-foreground">
              {dirty ? t('quick.saveFirst') : `${t('card.toGo', { stage: next })} ${miss.map((m) => reqText(ctx.i18n, m)).join(', ')}.`}
            </p>
          )}
          <div className="flex flex-wrap items-center justify-between gap-2">
            <Button variant="ghost" onClick={() => { onClose(); ctx.openCard(c.id) }}>
              {t('quick.seeCard')}
            </Button>
            {scope.permission.canMove && c.stage < 4 && (
              <Button disabled={dirty || miss.length > 0} onClick={() => { api.move(c.id, c.stage + 1, VIA); onClose() }}>
                {t('card.goTo', { stage: next })}
              </Button>
            )}
          </div>
        </div>
      </DialogContent>
    </Dialog>
  )
}
