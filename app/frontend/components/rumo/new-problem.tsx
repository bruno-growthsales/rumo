import { useEffect, useState } from 'react'
import { useForm } from '@inertiajs/react'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { useProject } from './context'

// Novo problema: o que incomoda, o impacto desejado, a área e (opcional) a primeira ideia.
export function NewProblem({ open, initialTitle = '', onClose }: { open: boolean; initialTitle?: string; onClose: () => void }) {
  const ctx = useProject()
  const [withIdea, setWithIdea] = useState(true)
  const form = useForm({ title: '', impact: '', area_id: '', idea: { title: '' } })
  useEffect(() => {
    if (open && initialTitle) form.setData('title', initialTitle)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [open, initialTitle])

  const submit = (e: React.FormEvent) => {
    e.preventDefault()
    form.transform((d) => (withIdea && d.idea.title.trim() ? d : { ...d, idea: { title: '' } }))
    form.post(`/projects/${ctx.project.id}/cards`, {
      headers: { 'X-Rumo-Via': 'Novo problema' },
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
            <DialogTitle>Novo problema</DialogTitle>
            <DialogDescription>Comece pelo que incomoda. As soluções vêm depois, como ideias com nota.</DialogDescription>
          </DialogHeader>
          <div className="grid gap-1.5">
            <Label htmlFor="np-title">Qual é o problema?</Label>
            <Input id="np-title" autoFocus value={form.data.title} onChange={(e) => form.setData('title', e.target.value)} placeholder="Ex.: Boletos vencem sem nenhum aviso" aria-invalid={!!form.errors.title} />
            {form.errors.title && <p className="text-xs text-terra-2">{form.errors.title}</p>}
          </div>
          <div className="grid gap-1.5">
            <Label htmlFor="np-impact">Impacto desejado</Label>
            <Input id="np-impact" value={form.data.impact} onChange={(e) => form.setData('impact', e.target.value)} placeholder="Ex.: Receber mais pagamentos em dia" />
          </div>
          <div className="grid gap-1.5">
            <Label>Área</Label>
            <Select value={form.data.area_id} onValueChange={(v) => form.setData('area_id', v)}>
              <SelectTrigger className="w-full bg-paper" aria-label="Área">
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
          {withIdea ? (
            <div className="grid gap-1.5">
              <Label htmlFor="np-idea">Primeira ideia (opcional)</Label>
              <Input id="np-idea" value={form.data.idea.title} onChange={(e) => form.setData('idea', { title: e.target.value })} placeholder="Comece com um verbo" />
            </div>
          ) : (
            <button type="button" className="justify-self-start text-sm text-muted-foreground underline-offset-2 hover:underline" onClick={() => setWithIdea(true)}>
              Já tenho uma ideia
            </button>
          )}
          <DialogFooter>
            <Button type="button" variant="ghost" onClick={onClose}>
              Cancelar
            </Button>
            <Button type="submit" disabled={form.processing || !form.data.title.trim()}>
              Criar problema
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  )
}
