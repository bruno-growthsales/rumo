import { useState } from 'react'
import { Form, Link, usePage } from '@inertiajs/react'
import { AuthLayout } from '@/layouts/auth-layout'
import { useI18n, type Key } from '@/lib/i18n'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { cn } from '@/lib/utils'
import { InvitationsPanel } from '@/components/rumo/invitations'

export default function NewProject({ templates }: { templates: string[] }) {
  const { t } = useI18n()
  const [template, setTemplate] = useState(templates[0])
  const { projects = [] } = usePage().props
  return (
    <AuthLayout title={t('projectNew.title')} subtitle={t('projectNew.subtitle')} before={<InvitationsPanel className="mb-6" />}>
      <Form action="/projects" method="post" className="grid gap-5">
        {({ processing, errors }) => (
          <>
            <div className="grid gap-1.5">
              <Label htmlFor="name">{t('projectNew.name')}</Label>
              <Input id="name" name="name" required autoFocus aria-invalid={!!errors.name} />
              {errors.name && <p className="text-xs text-danger-2">{errors.name}</p>}
            </div>
            <fieldset className="grid gap-2">
              <legend className="mb-2 text-sm font-medium">{t('projectNew.template')}</legend>
              <input type="hidden" name="template" value={template} />
              <div className="grid grid-cols-2 gap-2">
                {templates.map((tpl) => (
                  <button key={tpl} type="button" aria-pressed={template === tpl} onClick={() => setTemplate(tpl)} className={cn('h-11 rounded-lg border px-3 text-sm', template === tpl ? 'border-ink bg-ink text-paper' : 'border-line-3 bg-paper hover:bg-paper-2')}>
                    {t(`templates.${tpl}` as Key)}
                  </button>
                ))}
              </div>
            </fieldset>
            <Button type="submit" className="h-10" disabled={processing}>
              {t('projectNew.create')}
            </Button>
            {projects.length > 0 && (
              <Link href="/" className="text-center text-sm text-ink-3 underline-offset-2 hover:underline">
                {t('common.back')}
              </Link>
            )}
          </>
        )}
      </Form>
    </AuthLayout>
  )
}
