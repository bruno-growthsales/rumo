# Remoção de solução é reversível: a linha fica marcada e some das telas,
# com passos e responsáveis intactos para o "Desfazer".
class AddDiscardedAtToSolutions < ActiveRecord::Migration[8.1]
  def change
    add_column :solutions, :discarded_at, :datetime
    add_index :solutions, :discarded_at
  end
end
