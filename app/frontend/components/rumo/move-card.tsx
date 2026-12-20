import { CornerLeftUp } from 'lucide-react'
import { toast } from 'sonner'
import type { Card } from '@/types'
import { send } from '@/lib/actions'
import { ancestorsOf, childrenOf } from '@/lib/rumo'
import { Command, CommandEmpty, CommandInput, CommandItem, CommandList } from '@/components/ui/command'
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import { useProject } from './context'

// "Mover para…": escolhe o novo card de cima numa busca. No lugar de arrastar: a árvore fica
// num painel com rolagem e itens que abrem, onde soltar no lugar certo é frágil (e arrastar
// não funciona por teclado nem no toque). Vale o que o servidor confere: mesmo projeto, sem
// entrar num card que está dentro deste e só em card que a pessoa pode editar; vai pro histórico.
export function MoveCardDialog({ card, open, onClose, via }: { card: Card; open: boolean; onClose: () => void; via?: string }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const all = ctx.project.cards
  if (!open) return null
  const below = new Set<number>()
  const walk = (id: number) => childrenOf(all, id).forEach((k) => (below.add(k.id), walk(k.id)))
  walk(card.id)
  const options = all.filter((x) => x.projectId === card.projectId && x.id !== card.id && x.id !== card.parentId && !below.has(x.id) && x.stage !== 5 && x.canEdit)
  const path = (x: Card) => ancestorsOf(all, x).reverse().map((p) => p.title).join(' › ')
  const move = (parent: Card | null) =>
    send('patch', `/cards/${card.id}`, { parent_id: parent?.id ?? '' }, {
      via: via ?? ctx.via,
      onSuccess: () => {
        onClose()
        toast.success(parent ? t('card.kids.moved', { title: card.title, parent: parent.title }) : t('card.kids.movedOut', { title: card.title }))
      },
    })
  return (
    <Dialog open onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="gap-3 bg-paper-3 p-0 sm:max-w-[480px]">
        <DialogHeader className="px-4 pt-4">
          <DialogTitle>{t('card.kids.moveTitle')}</DialogTitle>
          <DialogDescription className="truncate">{card.title}</DialogDescription>
        </DialogHeader>
        <Command className="bg-transparent" label={t('card.kids.moveTitle')}>
          <CommandInput autoFocus placeholder={t('card.kids.movePick')} />
          <CommandList className="max-h-72">
            <CommandEmpty>{t('common.nothingFound')}</CommandEmpty>
            {card.parentId && (
              <CommandItem value={`__out ${t('card.kids.moveOut')}`} onSelect={() => move(null)}>
                <CornerLeftUp aria-hidden="true" /> {t('card.kids.moveOut')}
              </CommandItem>
            )}
            {options.map((x) => (
              <CommandItem key={x.id} value={`${x.title} ${path(x)} #${x.id}`} onSelect={() => move(x)}>
                <span className="min-w-0 flex-1 truncate">{x.title}</span>
                {x.parentId && <span className="max-w-[45%] truncate text-xs text-muted-foreground">{path(x)}</span>}
              </CommandItem>
            ))}
          </CommandList>
        </Command>
        <p className="px-4 pb-4 text-xs text-muted-foreground">{t('card.kids.moveHint')}</p>
      </DialogContent>
    </Dialog>
  )
}
