import { usePage } from '@inertiajs/react'
import { MailOpen } from 'lucide-react'
import { Button } from '@/components/ui/button'
import { send } from '@/lib/actions'
import { useI18n } from '@/lib/i18n'
import { cn } from '@/lib/utils'

// Convites pendentes de quem está logado. Aparece no topo das telas do projeto
// e na tela de novo projeto, para quem ainda não tem projeto nenhum.
export function InvitationsPanel({ className }: { className?: string }) {
  const { t } = useI18n()
  const { invitations = [] } = usePage().props
  if (!invitations.length) return null
  return (
    <section aria-labelledby="convites-titulo" className={cn('rounded-xl border border-brand-100 bg-brand-50 p-4 text-ink', className)}>
      <h2 id="convites-titulo" className="flex items-center gap-2 font-semibold">
        <MailOpen className="size-4 text-brand-2" aria-hidden="true" /> {t('invitations.title')}
      </h2>
      <p className="mt-0.5 text-sm text-ink-3">{t('invitations.hint')}</p>
      <ul className="mt-3 grid gap-2">
        {invitations.map((i) => (
          <li key={i.id} className="flex flex-wrap items-center gap-2 rounded-lg bg-paper-3 px-3 py-2">
            <span className="min-w-0 flex-1 text-sm">
              {i.inviterName ? t('invitations.from', { inviter: i.inviterName, project: i.projectName }) : t('invitations.to', { project: i.projectName })}
            </span>
            <Button size="sm" aria-label={t('invitations.acceptIn', { project: i.projectName })} onClick={() => send('post', `/invitations/${i.id}/accept`)}>
              {t('invitations.accept')}
            </Button>
            <Button size="sm" variant="outline" aria-label={t('invitations.declineIn', { project: i.projectName })} onClick={() => send('post', `/invitations/${i.id}/decline`)}>
              {t('invitations.decline')}
            </Button>
          </li>
        ))}
      </ul>
    </section>
  )
}
