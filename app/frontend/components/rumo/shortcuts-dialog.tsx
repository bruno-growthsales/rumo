import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from '@/components/ui/dialog'
import { useI18n } from '@/lib/i18n'
import type { ShortcutGroup } from '@/lib/shortcuts'

// Lista de atalhos (tecla ?). Mostra os mesmos grupos que o AppShell escuta.
export function ShortcutsDialog({ open, groups, onClose }: { open: boolean; groups: ShortcutGroup[]; onClose: () => void }) {
  const { t } = useI18n()
  return (
    <Dialog open={open} onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="bg-paper-3 sm:max-w-[440px]">
        <DialogHeader>
          <DialogTitle>{t('shortcuts.title')}</DialogTitle>
          <DialogDescription>{t('shortcuts.description')}</DialogDescription>
        </DialogHeader>
        <div className="grid max-h-[60vh] gap-4 overflow-y-auto">
          {groups.filter((g) => g.items.length).map((g) => (
            <section key={g.title} aria-label={g.title}>
              <h3 className="mb-1 text-xs font-medium tracking-wide text-muted-foreground uppercase">{g.title}</h3>
              <dl className="grid gap-1">
                {g.items.map((s) => (
                  <div key={s.keys.join('+') + s.label} className="flex min-h-8 items-center justify-between gap-4 text-sm">
                    <dt className="text-ink-2">{s.label}</dt>
                    <dd className="flex shrink-0 gap-1">
                      {s.keys.map((k) => (
                        <kbd key={k} className="inline-flex h-6 min-w-6 items-center justify-center rounded border border-line bg-paper-2 px-1.5 font-mono text-xs text-ink">
                          {k}
                        </kbd>
                      ))}
                    </dd>
                  </div>
                ))}
              </dl>
            </section>
          ))}
        </div>
      </DialogContent>
    </Dialog>
  )
}
