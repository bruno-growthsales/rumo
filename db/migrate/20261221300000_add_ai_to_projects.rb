# IA por projeto: desligada por padrão; limite mensal em centavos de dólar (nulo = sem limite).
class AddAiToProjects < ActiveRecord::Migration[8.1]
  def change
    add_column :projects, :ai_enabled, :boolean, default: false, null: false
    add_column :projects, :ai_monthly_limit_cents, :integer
  end
end
