# Tempo: horas estimadas no card e o cronômetro opcional (time_entries). O tempo por etapa
# vem do histórico (activity_logs), que não muda; o índice só deixa a leitura por tipo rápida.
class CreateTimeEntries < ActiveRecord::Migration[8.1]
  def change
    add_column :cards, :estimate_hours, :decimal, precision: 7, scale: 2

    create_table :time_entries do |t|
      t.references :card, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.datetime :started_at, null: false
      t.datetime :ended_at
      t.string :source, null: false, default: "timer"
      t.string :via
      t.string :note
      t.timestamps
    end
    # Um cronômetro aberto por pessoa.
    add_index :time_entries, :user_id, unique: true, where: "ended_at IS NULL", name: "index_time_entries_one_running_per_user"
    add_index :time_entries, %i[card_id started_at]

    add_index :activity_logs, %i[project_id what]
  end
end
