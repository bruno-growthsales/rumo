# Modo de trava por projeto (strict: só avança com o que a etapa pede; warn: pula com
# justificativa; free: pula sem pedir nada) e ICE ligado ou desligado em cada card.
class AddLockModeAndCardIce < ActiveRecord::Migration[8.1]
  def up
    add_column :projects, :lock_mode, :string, default: "warn", null: false
    # Projetos que já existem mantêm o comportamento de hoje: problemas com trava, tarefas livres.
    execute "UPDATE projects SET lock_mode = CASE WHEN flow = 'tasks' THEN 'free' ELSE 'strict' END"
    # nil: segue o projeto.
    add_column :cards, :ice_enabled, :boolean
  end

  def down
    remove_column :cards, :ice_enabled
    remove_column :projects, :lock_mode
  end
end
