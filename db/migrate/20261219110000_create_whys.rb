# 5 Porquês: até cinco frases por card, em ordem; uma pode ser a causa raiz.
class CreateWhys < ActiveRecord::Migration[8.1]
  def change
    create_table :whys do |t|
      t.references :card, null: false, foreign_key: true
      t.integer :position, null: false, default: 0
      t.string :body, null: false
      t.boolean :root, null: false, default: false
      t.timestamps
    end
    add_index :whys, :card_id, unique: true, where: "root", name: "index_whys_one_root_per_card"

    add_column :projects, :require_root_cause, :boolean, null: false, default: false
  end
end
