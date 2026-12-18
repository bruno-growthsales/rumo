# Ligações entre cards: bloqueio (com tipo de dependência e folga), relacionado e duplicado.
class CreateCardLinks < ActiveRecord::Migration[8.1]
  def change
    create_table :card_links do |t|
      t.references :from_card, null: false, foreign_key: { to_table: :cards, on_delete: :cascade }
      t.references :to_card, null: false, foreign_key: { to_table: :cards, on_delete: :cascade }
      t.string :kind, null: false, default: "blocks"
      # Só em blocks: fs, ss, ff, sf.
      t.string :dependency
      t.integer :lag_days, null: false, default: 0
      t.references :creator, foreign_key: { to_table: :users, on_delete: :nullify }
      t.timestamps
    end
    add_index :card_links, %i[from_card_id to_card_id], unique: true
    add_check_constraint :card_links, "from_card_id <> to_card_id", name: "card_links_not_self"
  end
end
