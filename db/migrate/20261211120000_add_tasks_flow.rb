# Modo tarefas: projeto sem travas de etapa e ICE que pode ser desligado; card com prazo próprio.
class AddTasksFlow < ActiveRecord::Migration[8.1]
  def change
    add_column :projects, :flow, :string, default: "problems", null: false
    add_column :projects, :ice_enabled, :boolean, default: true, null: false
    add_column :cards, :due_date, :date
  end
end
