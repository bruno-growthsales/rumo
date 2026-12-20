# projects.ice_enabled foi substituído por projects.prioritization ("none" = desligada).
# Só DDL e SQL: modelos do app podem esperar colunas de migrações posteriores.
# cards.ice_enabled (a escolha de cada card) continua.
class RemoveIceEnabledFromProjects < ActiveRecord::Migration[8.1]
  def up
    remove_column :projects, :ice_enabled
  end

  # A volta recria a coluna a partir do método, como ela ficava antes de sair.
  def down
    add_column :projects, :ice_enabled, :boolean, default: true, null: false
    execute "UPDATE projects SET ice_enabled = (prioritization <> 'none')"
  end
end
