# pgvector para a busca por significado (embeddings dos cards). Exige a imagem
# pgvector/pgvector:pg17 no Postgres: local, CI e produção.
class EnableVector < ActiveRecord::Migration[8.1]
  def change
    enable_extension "vector"
  end
end
