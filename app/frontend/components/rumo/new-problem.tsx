import { useEffect, useState } from 'react'
import { useForm } from '@inertiajs/react'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import type { CreatableProject } from '@/types'
import { useProject } from './context'

// Novo problema: o projeto, o que incomoda, o impacto desejado, a área e (opcional)
// a primeira ideia. "Salvar e criar ideias" cria e já abre o modal rápido do card.
export function NewProblem({ open, initialTitle = '', originId = null, projects, onClose }: { open: boolean; initialTitle?: string; originId?: number | null; projects: CreatableProject[]; onClose: () => void }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const [withIdea, setWithIdea] = useState(true)
  const here = projects.some((p) => p.id === ctx.project.id) ? ctx.project.id : (projects[0]?.id ?? ctx.project.id)
  const form = useForm({ project_id: here, title: '', impact: '', area_id: '', due_date: '', origin_card_id: '' as number | '', idea: { title: '' }, then: '' })
  const origin = originId ? ctx.project.cards.find((c) => c.id === originId) : null
  const chosen = projects.find((p) => p.id === form.data.project_id)
  const areas = chosen?.areas ?? ctx.project.areas
  // Projeto em modo tarefas: textos de tarefa, prazo e subtarefa no lugar de ideia.
  const task = (chosen?.flow ?? ctx.project.flow) === 'tasks'
  useEffect(() => {
    if (open && initialTitle) form.setData('title', initialTitle)
    // Problema que nasce de outro card (ex.: o que sobrou de uma meta não atingida)
    // fica no projeto do card de origem.
    if (open) form.setData((d) => ({ ...d, origin_card_id: originId ?? '', project_id: originId ? (origin?.projectId ?? ctx.project.id) : d.project_id }))
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [open, initialTitle, originId])

  const submit = (e: React.FormEvent | null, then = '') => {
    e?.preventDefault()
    // O projeto vai no endereço; o servidor só aceita projetos da própria pessoa.
    // back: "todos" faz o servidor voltar para "Todos os projetos" em vez do projeto escolhido.
    form.transform(({ project_id: _, due_date, ...d }) => ({ ...(withIdea && d.idea.title.trim() ? d : { ...d, idea: { title: '' } }), ...(task && due_date ? { due_date } : {}), then, ...(ctx.all ? { back: 'todos' } : {}) }))
    form.post(`/projects/${form.data.project_id}/cards`, {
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
            <DialogTitle>{task ? t('newProblem.titleTask') : t('newProblem.title')}</DialogTitle>
            <DialogDescription>{origin ? t('card.bornFrom', { title: origin.title }) : (task ? t('newProblem.subtitleTask') : t('newProblem.subtitle'))}</DialogDescription>
          </DialogHeader>
          <div className="grid gap-1.5">
            <Label htmlFor="np-title">{task ? t('newProblem.whatTask') : t('newProblem.what')}</Label>
            <Input id="np-title" autoFocus value={form.data.title} onChange={(e) => form.setData('title', e.target.value)} placeholder={task ? t('newProblem.whatTaskHint') : t('newProblem.whatHint')} aria-invalid={!!form.errors.title} />
            {form.errors.title && <p className="text-xs text-danger-2">{form.errors.title}</p>}
          </div>
          <div className="grid gap-1.5">
            <Label htmlFor="np-impact">{task ? t('newProblem.description') : t('newProblem.impact')}</Label>
            <Input id="np-impact" value={form.data.impact} onChange={(e) => form.setData('impact', e.target.value)} placeholder={task ? '' : t('newProblem.impactHint')} />
          </div>
          {task && (
            <div className="grid gap-1.5">
              <Label htmlFor="np-due">{t('newProblem.due')}</Label>
              <Input id="np-due" type="date" className="max-w-[220px]" value={form.data.due_date} onChange={(e) => form.setData('due_date', e.target.value)} />
            </div>
          )}
          <div className="grid gap-4 sm:grid-cols-2">
            <div className="grid gap-1.5">
              <Label>{t('newProblem.project')}</Label>
              {/* A área depende do projeto: trocar o projeto limpa a área escolhida. */}
              <Select value={String(form.data.project_id)} onValueChange={(v) => form.setData((d) => ({ ...d, project_id: Number(v), area_id: '' }))} disabled={!!originId || projects.length < 2}>
                <SelectTrigger className="w-full bg-paper" aria-label={t('newProblem.project')}>
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  {projects.map((p) => (
                    <SelectItem key={p.id} value={String(p.id)}>
                      {p.name}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <div className="grid gap-1.5">
              <Label>{t('newProblem.area')}</Label>
              <Select value={form.data.area_id} onValueChange={(v) => form.setData('area_id', v)}>
                <SelectTrigger className="w-full bg-paper" aria-label={t('newProblem.area')}>
                  <SelectValue placeholder={t('common.chooseArea')} />
                </SelectTrigger>
                <SelectContent>
                  {areas.map((a) => (
                    <SelectItem key={a.id} value={String(a.id)}>
                      {a.name}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
          </div>
          {withIdea ? (
            <div className="grid gap-1.5">
              <Label htmlFor="np-idea">{task ? t('newProblem.firstSubtask') : t('newProblem.firstIdea')}</Label>
              <Input id="np-idea" value={form.data.idea.title} onChange={(e) => form.setData('idea', { title: e.target.value })} placeholder={t('sol.titlePlaceholder')} />
            </div>
          ) : (
            <button type="button" className="justify-self-start text-sm text-muted-foreground underline-offset-2 hover:underline" onClick={() => setWithIdea(true)}>
              {task ? t('newProblem.haveSubtask') : t('newProblem.haveIdea')}
            </button>
          )}
          <DialogFooter>
            <Button type="button" variant="ghost" onClick={onClose}>
              {t('common.cancel')}
            </Button>
            <Button type="submit" variant="outline" disabled={form.processing || !form.data.title.trim()}>
              {task ? t('newProblem.createTask') : t('newProblem.create')}
            </Button>
            <Button type="button" disabled={form.processing || !form.data.title.trim()} onClick={() => submit(null, 'quick')}>
              {task ? t('newProblem.saveAndSubtasks') : t('newProblem.saveAndIdeas')}
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  )
}
