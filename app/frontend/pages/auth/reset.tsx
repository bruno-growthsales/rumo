import { Form } from '@inertiajs/react'
import { AuthLayout } from '@/layouts/auth-layout'
import { useI18n } from '@/lib/i18n'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'

export default function Reset({ token }: { token: string }) {
  const { t } = useI18n()
  return (
    <AuthLayout title={t('auth.resetTitle')}>
      <Form action={`/passwords/${token}`} method="patch" className="grid gap-4">
        {({ processing, errors }) => (
          <>
            <div className="grid gap-1.5">
              <Label htmlFor="password">{t('auth.newPassword')}</Label>
              <Input id="password" name="password" type="password" autoComplete="new-password" minLength={8} required autoFocus />
            </div>
            <div className="grid gap-1.5">
              <Label htmlFor="confirm">{t('auth.repeatPassword')}</Label>
              <Input id="confirm" name="password_confirmation" type="password" autoComplete="new-password" required aria-invalid={!!errors.password_confirmation} />
              {(errors.password_confirmation || errors.password) && <p className="text-xs text-danger-2">{errors.password_confirmation || errors.password}</p>}
            </div>
            <Button type="submit" className="h-10" disabled={processing}>
              {t('auth.savePassword')}
            </Button>
          </>
        )}
      </Form>
    </AuthLayout>
  )
}
