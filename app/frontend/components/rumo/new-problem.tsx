import { useEffect, useState } from 'react'
import { useForm } from '@inertiajs/react'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { useProject } from './context'

// Novo problema: o que incomoda, o impacto desejado, a área e (opcional) a primeira ideia.
export function NewProblem({ open, initialTitle = '', originId = null, onClose }: { open: boolean; initialTitle?: string; originId?: number | null; onClose: () => void }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const [withIdea, setWithIdea] = useState(true)
  const form = useForm({ title: '', impact: '', area_id: '', origin_card_id: '' as number | '', idea: { title: '' } })
  const origin = originId ? ctx.project.cards.find((c) => c.id === originId) : null
  useEffect(() => {
    if (open && initialTitle) form.setData('title', initialTitle)
    // Problema que nasce de outro card (ex.: o que sobrou de uma meta não atingida).
    if (open) form.setData('origin_card_id', originId ?? '')
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [open, initialTitle, originId])

  const submit = (e: React.FormEvent) => {
    e.preventDefault()
    form.transform((d) => (withIdea && d.idea.title.trim() ? d : { ...d, idea: { title: '' } }))
    form.post(`/projects/${ctx.project.id}/cards`, {
      headers: { 'X-Rumo-Via': 'new_problem' },
      preserveScroll: true,
      onSuccess: () => {
        form.reset()
        onClose()
      },
    })
  }

  return (
    <Dialog open={open} onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="bg-paper-3 sm:max-w-[560px]">
        <form onSubmit={submit} className="grid gap-4">
          <DialogHeader>
            <DialogTitle>{t('newProblem.title')}</DialogTitle>
            <DialogDescription>{origin ? t('card.bornFrom', { title: origin.title }) : t('newProblem.subtitle')}</DialogDescription>
          </DialogHeader>
          <div className="grid gap-1.5">
            <Label htmlFor="np-title">{t('newProblem.what')}</Label>
            <Input id="np-title" autoFocus value={form.data.title} onChange={(e) => form.setData('title', e.target.value)} placeholder={t('newProblem.whatHint')} aria-invalid={!!form.errors.title} />
            {form.errors.title && <p className="text-xs text-danger-2">{form.errors.title}</p>}
          </div>
          <div className="grid gap-1.5">
            <Label htmlFor="np-impact">{t('newProblem.impact')}</Label>
            <Input id="np-impact" value={form.data.impact} onChange={(e) => form.setData('impact', e.target.value)} placeholder={t('newProblem.impactHint')} />
          </div>
          <div className="grid gap-1.5">
            <Label>{t('newProblem.area')}</Label>
            <Select value={form.data.area_id} onValueChange={(v) => form.setData('area_id', v)}>
              <SelectTrigger className="w-full bg-paper" aria-label={t('newProblem.area')}>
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
          {withIdea ? (
            <div className="grid gap-1.5">
              <Label htmlFor="np-idea">{t('newProblem.firstIdea')}</Label>
              <Input id="np-idea" value={form.data.idea.title} onChange={(e) => form.setData('idea', { title: e.target.value })} placeholder={t('sol.titlePlaceholder')} />
            </div>
          ) : (
            <button type="button" className="justify-self-start text-sm text-muted-foreground underline-offset-2 hover:underline" onClick={() => setWithIdea(true)}>
              {t('newProblem.haveIdea')}
            </button>
          )}
          <DialogFooter>
            <Button type="button" variant="ghost" onClick={onClose}>
              {t('common.cancel')}
            </Button>
            <Button type="submit" disabled={form.processing || !form.data.title.trim()}>
              {t('newProblem.create')}
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  )
}
