import { useEffect, type ReactNode } from 'react'
import { Link, router, usePage } from '@inertiajs/react'
import { toast } from 'sonner'
import { LogOut, Plus, Settings, UserRound } from 'lucide-react'
import { Toaster } from '@/components/ui/sonner'
import { TooltipProvider } from '@/components/ui/tooltip'
import { Button } from '@/components/ui/button'
import { Select, SelectContent, SelectItem, SelectSeparator, SelectTrigger, SelectValue } from '@/components/ui/select'
import { DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuLabel, DropdownMenuSeparator, DropdownMenuTrigger } from '@/components/ui/dropdown-menu'
import { NotificationsBell } from '@/components/rumo/notifications'
import { COLORS } from '@/lib/rumo'
import { cn } from '@/lib/utils'

export const TABS = [
  { value: 'quadro', label: 'Quadro' },
  { value: 'decidir', label: 'Decidir' },
  { value: 'fazer', label: 'Fazer' },
  { value: 'medir', label: 'Medir' },
  { value: 'bi', label: 'BI' },
  { value: 'ajustes', label: 'Configurações' },
] as const
export type Tab = (typeof TABS)[number]['value']

type Props = { projectId: number; tab: Tab; onNewProblem?: () => void; children: ReactNode }

// Toasts das mensagens do servidor (notice/alert).
export function useFlashToasts() {
  const { flash } = usePage()
  useEffect(() => {
    if (flash.notice) toast.success(flash.notice)
    if (flash.alert) toast.error(flash.alert)
  }, [flash])
}

export function AppShell({ projectId, tab, onNewProblem, children }: Props) {
  const { auth, projects = [] } = usePage().props
  useFlashToasts()
  const user = auth?.user
  const href = (t: Tab) => (t === 'ajustes' ? `/projects/${projectId}/configuracoes` : t === 'quadro' ? `/projects/${projectId}` : `/projects/${projectId}/${t}`)

  return (
    <TooltipProvider delayDuration={300}>
      <div className="min-h-screen bg-paper text-ink">
        <header className="sticky top-0 z-30 border-b border-line bg-[rgba(245,243,239,.86)] backdrop-blur-md">
          <div className="mx-auto flex max-w-[1600px] flex-wrap items-center gap-x-4 gap-y-2 px-4 py-2 md:px-6">
            <Link href="/" className="mr-1 text-[15px] font-bold tracking-tight" aria-label="Rumo, início">
              Rumo<span className="text-terra">.</span>
            </Link>
            <Select
              value={String(projectId)}
              onValueChange={(v) => (v === 'novo' ? router.visit('/projects/new') : router.visit(`/projects/${v}`))}
            >
              <SelectTrigger className="h-9 w-[200px] bg-paper-3" aria-label="Projeto">
                <SelectValue />
              </SelectTrigger>
              <SelectContent>
                {projects.map((p) => (
                  <SelectItem key={p.id} value={String(p.id)}>
                    {p.name}
                  </SelectItem>
                ))}
                <SelectSeparator />
                <SelectItem value="novo">Novo projeto…</SelectItem>
              </SelectContent>
            </Select>
            <nav aria-label="Telas" className="order-last -mx-1 flex w-full gap-1 overflow-x-auto md:order-none md:w-auto">
              {TABS.map((t) => (
                <Link
                  key={t.value}
                  href={href(t.value)}
                  preserveScroll
                  aria-current={tab === t.value ? 'page' : undefined}
                  className={cn(
                    'inline-flex h-9 items-center rounded-md px-3 text-sm whitespace-nowrap text-muted-foreground transition-colors hover:bg-paper-2 hover:text-ink',
                    tab === t.value && 'bg-ink text-paper hover:bg-ink hover:text-paper',
                  )}
                >
                  {t.label}
                </Link>
              ))}
            </nav>
            <div className="ml-auto flex items-center gap-1">
              <NotificationsBell />
              {user && (
                <DropdownMenu>
                  <DropdownMenuTrigger asChild>
                    <button type="button" className="inline-flex size-10 items-center justify-center rounded-full" aria-label={`Conta de ${user.name}`}>
                      <span className="inline-flex size-8 items-center justify-center rounded-full text-xs font-semibold" style={{ background: COLORS[user.color].bg, color: COLORS[user.color].fg }}>
                        {user.initials}
                      </span>
                    </button>
                  </DropdownMenuTrigger>
                  <DropdownMenuContent align="end" className="w-56">
                    <DropdownMenuLabel className="font-normal">
                      <span className="block text-sm font-medium">{user.name}</span>
                      <span className="block truncate text-xs text-muted-foreground">{user.email}</span>
                    </DropdownMenuLabel>
                    <DropdownMenuSeparator />
                    <DropdownMenuItem onSelect={() => router.visit(`/projects/${projectId}/configuracoes/perfil`)}>
                      <UserRound /> Perfil
                    </DropdownMenuItem>
                    <DropdownMenuItem onSelect={() => router.visit(`/projects/${projectId}/configuracoes/avisos`)}>
                      <Settings /> Notificações
                    </DropdownMenuItem>
                    <DropdownMenuSeparator />
                    <DropdownMenuItem onSelect={() => router.delete('/session')}>
                      <LogOut /> Sair
                    </DropdownMenuItem>
                  </DropdownMenuContent>
                </DropdownMenu>
              )}
              {onNewProblem && (
                <Button onClick={onNewProblem} className="ml-1 h-9">
                  <Plus aria-hidden="true" /> <span className="hidden sm:inline">Novo problema</span>
                  <span className="sr-only sm:hidden">Novo problema</span>
                </Button>
              )}
            </div>
          </div>
        </header>
        <main className="mx-auto max-w-[1600px] px-4 py-6 md:px-6">{children}</main>
        <Toaster position="bottom-center" />
      </div>
    </TooltipProvider>
  )
}

export function PageHeading({ question, answer, children }: { question: string; answer: string; children?: ReactNode }) {
  return (
    <div className="mb-5 flex flex-wrap items-end justify-between gap-4">
      <div className="min-w-0">
        <h1 className="text-[28px] leading-tight font-bold tracking-[-0.03em] md:text-[34px]">{question}</h1>
        <p className="mt-1 text-[15px] text-ink-3">{answer}</p>
      </div>
      {children}
    </div>
  )
}
