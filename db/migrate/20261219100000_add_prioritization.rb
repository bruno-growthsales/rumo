# Priorização por método (ICE, RICE ou Impacto × Esforço) no lugar do "ICE: ligado".
# Alcance e esforço da ideia servem ao RICE. A coluna ice_enabled do projeto fica
# por enquanto (sai numa migração seguinte); aqui ela vira o método inicial.
class AddPrioritization < ActiveRecord::Migration[8.1]
  # ICE ligado vira o método ICE; desligado, priorização desligada (modo do ICE fica igual).
  BACKFILL = "UPDATE projects SET prioritization = CASE WHEN ice_enabled THEN 'ice' ELSE 'none' END".freeze

  def up
    add_column :projects, :prioritization, :string, default: "ice", null: false
    add_column :solutions, :reach, :integer
    add_column :solutions, :effort, :decimal, precision: 10, scale: 2
    execute BACKFILL
  end

  def down
    execute "UPDATE projects SET ice_enabled = (prioritization <> 'none')"
    remove_column :solutions, :effort
    remove_column :solutions, :reach
    remove_column :projects, :prioritization
  end
end
