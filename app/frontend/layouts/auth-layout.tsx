import type { ReactNode } from 'react'
import { Head } from '@inertiajs/react'
import { Toaster } from '@/components/ui/sonner'
import { Logo } from '@/components/rumo/logo'
import { useFlashToasts } from './app-shell'

export function AuthLayout({ title, subtitle, children }: { title: string; subtitle?: string; children: ReactNode }) {
  useFlashToasts()
  return (
    <div className="flex min-h-screen items-center justify-center bg-paper px-4 py-10 text-ink">
      <Head title={title} />
      <main className="w-full max-w-[400px]">
        <p className="mb-8 flex justify-center">
          <Logo size="lg" />
        </p>
        <div className="rounded-2xl border bg-paper-3 p-6 shadow-card sm:p-8">
          <h1 className="text-xl font-bold tracking-tight">{title}</h1>
          {subtitle && <p className="mt-1 text-sm text-ink-3">{subtitle}</p>}
          <div className="mt-6">{children}</div>
        </div>
      </main>
      <Toaster position="top-center" />
    </div>
  )
}
