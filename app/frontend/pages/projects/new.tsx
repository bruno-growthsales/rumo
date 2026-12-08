import { useState } from 'react'
import { Form, Link, usePage } from '@inertiajs/react'
import { AuthLayout } from '@/layouts/auth-layout'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { cn } from '@/lib/utils'

export default function NewProject({ templates }: { templates: string[] }) {
  const [template, setTemplate] = useState(templates[0])
  const { projects = [] } = usePage().props
  return (
    <AuthLayout title="Novo projeto" subtitle="Escolha um modelo para começar com as áreas certas. Dá para mudar depois.">
      <Form action="/projects" method="post" className="grid gap-5">
        {({ processing, errors }) => (
          <>
            <div className="grid gap-1.5">
              <Label htmlFor="name">Nome do projeto</Label>
              <Input id="name" name="name" required autoFocus aria-invalid={!!errors.name} />
              {errors.name && <p className="text-xs text-terra-2">{errors.name}</p>}
            </div>
            <fieldset className="grid gap-2">
              <legend className="mb-2 text-sm font-medium">Modelo</legend>
              <input type="hidden" name="template" value={template} />
              <div className="grid grid-cols-2 gap-2">
                {templates.map((t) => (
                  <button key={t} type="button" aria-pressed={template === t} onClick={() => setTemplate(t)} className={cn('h-11 rounded-lg border px-3 text-sm', template === t ? 'border-ink bg-ink text-paper' : 'border-line-3 bg-paper hover:bg-paper-2')}>
                    {t}
                  </button>
                ))}
              </div>
            </fieldset>
            <Button type="submit" className="h-10" disabled={processing}>
              Criar projeto
            </Button>
            {projects.length > 0 && (
              <Link href="/" className="text-center text-sm text-ink-3 underline-offset-2 hover:underline">
                Voltar
              </Link>
            )}
          </>
        )}
      </Form>
    </AuthLayout>
  )
}
