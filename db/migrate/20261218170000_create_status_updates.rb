# Atualizações de status dos cards (só acrescenta) e os pedidos automáticos de atualização.
class CreateStatusUpdates < ActiveRecord::Migration[8.1]
  def change
    create_table :status_updates do |t|
      t.references :card, null: false, foreign_key: { on_delete: :cascade }
      # Quem escreveu pode sair do sistema; o nome fica guardado.
      t.references :user, foreign_key: { on_delete: :nullify }
      t.string :author_name, null: false
      t.string :health, null: false
      t.string :note
      t.datetime :created_at, null: false
      t.index %i[card_id created_at]
    end

    create_table :status_requests do |t|
      t.references :card, null: false, foreign_key: { on_delete: :cascade }
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.datetime :answered_at
      t.timestamps
      # Um pedido em aberto por card e pessoa.
      t.index %i[card_id user_id], unique: true, where: "answered_at IS NULL", name: "index_status_requests_open"
    end

    # Dias sem atividade em Executando até pedir atualização.
    add_column :projects, :status_stale_days, :integer, default: 3, null: false
  end
end
