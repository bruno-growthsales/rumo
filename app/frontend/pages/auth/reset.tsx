import { Form } from '@inertiajs/react'
import { AuthLayout } from '@/layouts/auth-layout'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'

export default function Reset({ token }: { token: string }) {
  return (
    <AuthLayout title="Nova senha">
      <Form action={`/passwords/${token}`} method="patch" className="grid gap-4">
        {({ processing, errors }) => (
          <>
            <div className="grid gap-1.5">
              <Label htmlFor="password">Nova senha</Label>
              <Input id="password" name="password" type="password" autoComplete="new-password" minLength={8} required autoFocus />
            </div>
            <div className="grid gap-1.5">
              <Label htmlFor="confirm">Repita a senha</Label>
              <Input id="confirm" name="password_confirmation" type="password" autoComplete="new-password" required aria-invalid={!!errors.password_confirmation} />
              {(errors.password_confirmation || errors.password) && <p className="text-xs text-terra-2">{errors.password_confirmation || errors.password}</p>}
            </div>
            <Button type="submit" className="h-10" disabled={processing}>
              Salvar senha
            </Button>
          </>
        )}
      </Form>
    </AuthLayout>
  )
}
