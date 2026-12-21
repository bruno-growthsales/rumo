# Cada chamada à IA: quem, para quê, qual modelo, tokens e custo (centavos de dólar, com fração).
class CreateAiUsages < ActiveRecord::Migration[8.1]
  def change
    create_table :ai_usages do |t|
      t.references :project, null: false, foreign_key: true
      t.references :user, foreign_key: { on_delete: :nullify }
      t.string :task, null: false
      t.string :model, null: false
      t.integer :tokens_in, null: false, default: 0
      t.integer :tokens_out, null: false, default: 0
      t.decimal :cost_cents, precision: 12, scale: 4, null: false, default: 0
      t.datetime :created_at, null: false
    end
    add_index :ai_usages, %i[project_id created_at]
  end
end
