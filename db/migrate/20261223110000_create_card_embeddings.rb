# Vetor de significado de cada card (título, impacto, aprendizado e ideias), para achar
# cards parecidos pelo sentido. Um por card; o content_hash evita recalcular o mesmo texto.
# 1536 dimensões: cabe no índice HNSW (vector indexa até 2000) e é o tamanho que
# Ai::EMBEDDING_DIMENSIONS corta. Trocar de modelo é recalcular, não mudar a coluna.
class CreateCardEmbeddings < ActiveRecord::Migration[8.1]
  def change
    create_table :card_embeddings do |t|
      t.references :card, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.string :model, null: false
      t.string :content_hash, null: false
      t.vector :embedding, limit: 1536, null: false
      t.timestamps
    end
    add_index :card_embeddings, :embedding, using: :hnsw, opclass: :vector_cosine_ops
  end
end
