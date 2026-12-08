import { Form, Link } from '@inertiajs/react'
import { AuthLayout } from '@/layouts/auth-layout'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'

export default function Forgot() {
  return (
    <AuthLayout title="Esqueci a senha" subtitle="Mandamos um link para você criar uma nova.">
      <Form action="/passwords" method="post" className="grid gap-4">
        {({ processing }) => (
          <>
            <div className="grid gap-1.5">
              <Label htmlFor="email">E-mail</Label>
              <Input id="email" name="email_address" type="email" autoComplete="email" required autoFocus />
            </div>
            <Button type="submit" className="h-10" disabled={processing}>
              Enviar link
            </Button>
            <Link href="/session/new" className="text-center text-sm text-ink-3 underline-offset-2 hover:underline">
              Voltar para o login
            </Link>
          </>
        )}
      </Form>
    </AuthLayout>
  )
}
