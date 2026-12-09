// Marca do Rumo: uma seta de direção dentro de um quadrado arredondado.
export function LogoMark({ className = 'size-6' }: { className?: string }) {
  return (
    <svg viewBox="0 0 32 32" className={className} aria-hidden="true">
      <rect width="32" height="32" rx="8" fill="var(--brand)" />
      <path d="M9 23 L16 8 L23 23 L16 19 Z" fill="var(--paper-3)" />
    </svg>
  )
}

export function Logo({ size = 'md', compact }: { size?: 'md' | 'lg'; compact?: boolean }) {
  return (
    <span className={size === 'lg' ? 'inline-flex items-center gap-2.5 text-2xl font-bold tracking-tight' : 'inline-flex items-center gap-2 text-[15px] font-bold tracking-tight'}>
      <LogoMark className={size === 'lg' ? 'size-8' : 'size-6'} />
      {/* No celular o cabeçalho mostra só o símbolo, pra caber tudo numa linha. */}
      <span className={compact ? 'hidden sm:inline' : undefined}>Rumo</span>
    </span>
  )
}
