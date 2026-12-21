# Limite mensal de IA do projeto (centavos de dólar; nulo = sem limite). Bloqueia antes de
# chamar o provedor quando o gasto do mês (fuso do app) já chegou ao limite.
class Ai::Budget
  def initialize(project, now: Time.current)
    @project = project
    @now = now
  end

  def limit_cents = @project.ai_monthly_limit_cents
  def spent_cents = @project.ai_usages.where(created_at: @now.all_month).sum(:cost_cents)
  def exceeded? = limit_cents.present? && spent_cents >= limit_cents

  def to_h
    { limitCents: limit_cents, spentCents: spent_cents.to_f.round(4), calls: @project.ai_usages.where(created_at: @now.all_month).count, exceeded: exceeded? }
  end
end
