import { useEffect, useState } from 'react'
import type { Card, Requirement } from '@/types'
import { api } from '@/lib/actions'
import { reqText } from '@/lib/rumo'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import { Button } from '@/components/ui/button'
import { Label } from '@/components/ui/label'
import { Textarea } from '@/components/ui/textarea'
import { useProject } from './context'

export type Skip = { cardId: number; to: number; missing: Requirement[]; via: string }

// Modo aviso: pular etapa com requisito faltando pede uma justificativa,
// que fica no histórico do card junto com o que ficou para trás.
export function SkipDialog({ skip, card, onClose }: { skip: Skip | null; card: Card | null; onClose: () => void }) {
  const ctx = useProject()
  const { t } = ctx.i18n
  const [reason, setReason] = useState('')
  useEffect(() => setReason(''), [skip])
  const why = reason.trim()
  if (!skip || !card) return <Dialog open={false} />
  const confirm = () => why && api.move(card.id, skip.to, skip.via, why, onClose)
  return (
    <Dialog open onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="bg-paper-3 sm:max-w-[520px]">
        <DialogHeader>
          <DialogTitle>{t('skip.title', { stage: ctx.stage(skip.to) })}</DialogTitle>
          <DialogDescription className="truncate">{card.title}</DialogDescription>
        </DialogHeader>
        <form
          className="grid gap-5"
          onSubmit={(e) => {
            e.preventDefault()
            confirm()
          }}
        >
          <div className="grid gap-1.5 text-sm">
            <p className="font-medium">{t('skip.missing')}</p>
            <ul className="list-disc space-y-0.5 pl-5 text-ink-3">
              {skip.missing.map((m) => (
                <li key={m.key}>{reqText(ctx.i18n, m)}</li>
              ))}
            </ul>
          </div>
          <div className="grid gap-1.5">
            <Label htmlFor="skip-reason">{t('skip.reason')}</Label>
            <Textarea id="skip-reason" autoFocus value={reason} onChange={(e) => setReason(e.target.value)} placeholder={t('skip.reasonHint')} />
          </div>
          <DialogFooter>
            <Button type="button" variant="outline" onClick={onClose}>
              {t('common.back')}
            </Button>
            <Button type="submit" disabled={!why}>
              {t('skip.confirm', { stage: ctx.stage(skip.to) })}
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  )
}
