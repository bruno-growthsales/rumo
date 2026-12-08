import { router, usePage } from '@inertiajs/react'
import { Bell } from 'lucide-react'
import { Popover, PopoverContent, PopoverTrigger } from '@/components/ui/popover'
import { Button } from '@/components/ui/button'
import { api } from '@/lib/actions'
import { cn } from '@/lib/utils'

const LABEL: Record<string, string> = { prazo: 'Prazo', falta: 'Pendência', resp: 'Responsável', etapa: 'Etapa', trava: 'Travada', medicao: 'Medição' }

export function NotificationsBell() {
  const { notifications = [] } = usePage().props
  const unread = notifications.filter((n) => !n.seen)
  return (
    <Popover onOpenChange={(open) => !open && unread.length && api.markRead(unread.map((n) => n.key))}>
      <PopoverTrigger asChild>
        <Button variant="ghost" size="icon" className="relative size-10" aria-label={unread.length ? `Notificações, ${unread.length} novas` : 'Notificações'}>
          <Bell className="size-5" aria-hidden="true" />
          {unread.length > 0 && <span className="absolute top-1.5 right-1.5 min-w-4 rounded-full bg-terra px-1 text-[10px] leading-4 font-semibold text-white">{unread.length}</span>}
        </Button>
      </PopoverTrigger>
      <PopoverContent align="end" className="w-[min(400px,calc(100vw-16px))] p-0">
        <div className="flex items-center justify-between border-b px-4 py-3">
          <h2 className="text-sm font-semibold">Notificações</h2>
          {unread.length > 0 && (
            <button type="button" className="text-xs text-muted-foreground underline-offset-2 hover:underline" onClick={() => api.markRead(unread.map((n) => n.key))}>
              Marcar como lidas
            </button>
          )}
        </div>
        {notifications.length === 0 ? (
          <p className="p-6 text-center text-sm text-muted-foreground">Nada por aqui. Avisamos quando algo pedir sua atenção.</p>
        ) : (
          <ul className="max-h-[60vh] overflow-y-auto py-1">
            {notifications.map((n) => (
              <li key={n.key}>
                <button
                  type="button"
                  onClick={() => router.visit(`/projects/${n.project_id}?card=${n.card_id}`)}
                  className={cn('flex w-full gap-3 px-4 py-2.5 text-left hover:bg-paper-2', !n.seen && 'bg-terra-50/60')}
                >
                  <span className={cn('mt-1.5 size-2 shrink-0 rounded-full', n.hot ? 'bg-terra' : n.seen ? 'bg-transparent' : 'bg-ink')} aria-hidden="true" />
                  <span className="min-w-0 flex-1">
                    <span className="block truncate text-sm font-medium">{n.title}</span>
                    <span className={cn('block text-xs', n.hot ? 'text-terra-2' : 'text-ink-3')}>{n.text}</span>
                    <span className="block truncate text-xs text-muted-foreground">
                      {LABEL[n.kind]} · {n.sub}
                    </span>
                  </span>
                </button>
              </li>
            ))}
          </ul>
        )}
      </PopoverContent>
    </Popover>
  )
}
