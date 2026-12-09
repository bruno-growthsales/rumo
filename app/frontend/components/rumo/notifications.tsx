import { router, usePage } from '@inertiajs/react'
import { Bell } from 'lucide-react'
import type { Notice } from '@/types'
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover'
import { Button } from '@/components/ui/button'
import { api } from '@/lib/actions'
import { openQueue } from '@/lib/rumo'
import { useI18n, type I18n, type Key } from '@/lib/i18n'
import { cn } from '@/lib/utils'

// Texto do aviso, montado a partir da chave e dos parâmetros vindos do servidor.
export function noticeText({ t }: I18n, n: Notice, stage: (i: number) => string) {
  switch (n.kind) {
    case 'prazo': {
      const d = n.params.days ?? 0
      return d === 0 ? t('notices.dueToday') : d < 0 ? t('notices.overdue', { count: -d }) : t('notices.dueIn', { count: d })
    }
    case 'trava': return t('notices.blocked')
    case 'falta': return t('notices.unassigned', { count: n.params.count })
    case 'medicao': return t('notices.measureOver')
    case 'resp': return t('notices.newOwner')
    case 'mencao': return t('notices.mention', { actor: n.actor })
    case 'etapa': return t('notices.stage', { from: stage(n.params.from ?? 0), to: stage(n.params.to ?? 0) })
  }
}

export function NotificationsBell() {
  const i18n = useI18n()
  const { t, fmt } = i18n
  const page = usePage()
  const { notifications = [], projects = [] } = page.props
  // A fila só existe dentro de um projeto (precisa dos cards na tela).
  const onProject = /^\/projects\/\d+(\/(decidir|fazer|medir|bi))?$/.test(page.url.split('?')[0])
  const projectId = Number(page.url.match(/^\/projects\/(\d+)/)?.[1]) || projects[0]?.id
  const unread = notifications.filter((n) => !n.seen)
  const stage = (i: number) => t(`stages.${['idea', 'planning', 'executing', 'measuring', 'finished', 'canceled'][i]}` as Key)
  return (
    <Popover onOpenChange={(open) => !open && unread.length && api.markRead(unread.map((n) => n.key))}>
      <PopoverTrigger asChild>
        <Button variant="ghost" size="icon" className="relative size-10" aria-label={unread.length ? t('notices.unread', { count: unread.length }) : t('notices.title')}>
          <Bell className="size-5" aria-hidden="true" />
          {unread.length > 0 && <span className="absolute top-1.5 right-1.5 min-w-4 rounded-full bg-danger px-1 text-[10px] leading-4 font-semibold text-white">{unread.length}</span>}
        </Button>
      </PopoverTrigger>
      <PopoverContent align="end" className="w-[min(400px,calc(100vw-16px))] p-0">
        <div className="flex items-center justify-between border-b px-4 py-3">
          <h2 className="text-sm font-semibold">{t('notices.title')}</h2>
          {unread.length > 0 && (
            <button type="button" className="text-xs text-muted-foreground underline-offset-2 hover:underline" onClick={() => api.markRead(unread.map((n) => n.key))}>
              {t('notices.markRead')}
            </button>
          )}
        </div>
        {notifications.length === 0 ? (
          <p className="p-6 text-center text-sm text-muted-foreground">{t('notices.empty')}</p>
        ) : (
          <ul className="max-h-[60vh] divide-y overflow-y-auto">
            {notifications.map((n) => (
              <li key={n.key}>
                <button type="button" onClick={() => router.visit(`/projects/${n.project_id}?card=${n.card_id}`)} className={cn('flex w-full gap-3 px-4 py-2.5 text-left hover:bg-paper-2')}>
                  <span className={cn('mt-1.5 size-2 shrink-0 rounded-full', n.hot ? 'bg-danger' : n.seen ? 'bg-transparent' : 'bg-brand')} aria-hidden="true" />
                  <span className="min-w-0 flex-1">
                    <span className="block truncate text-sm font-medium">{n.title}</span>
                    <span className={cn('block text-xs', n.hot ? 'text-danger-2' : 'text-ink-3')}>{noticeText(i18n, n, stage)}</span>
                    <span className="block truncate text-xs text-muted-foreground">
                      {t(`notices.kinds.${n.kind}` as Key)} · {n.actor ? `${n.actor} · ${fmt(n.at)} · ` : ''}{n.sub}
                    </span>
                  </span>
                </button>
              </li>
            ))}
          </ul>
        )}
        {/* Rodapé do design: ajustar avisos e abrir a fila de pendências. */}
        <div className="flex flex-wrap items-center justify-between gap-2 border-t px-4 py-3">
          <Button variant="ghost" size="sm" onClick={() => projectId && router.visit(`/projects/${projectId}/configuracoes/avisos`)} disabled={!projectId}>
            {t('notices.adjust')}
          </Button>
          {onProject && (
            <Button variant="outline" size="sm" onClick={openQueue}>
              {t('queue.open')}
            </Button>
          )}
        </div>
      </PopoverContent>
    </Popover>
  )
}
