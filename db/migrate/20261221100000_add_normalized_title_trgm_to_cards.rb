# Aviso de card repetido (Card.similar_to): índice de trigramas no título em minúsculas
# e sem acento. translate() no lugar de unaccent() porque é imutável (dá pra indexar sem
# função própria, que o schema.rb não guarda). A expressão precisa ser igual à de Card.
class AddNormalizedTitleTrgmToCards < ActiveRecord::Migration[8.1]
  def change
    add_index :cards, "translate(lower(title), 'áàâãäéèêëíìîïóòôõöúùûüçñ', 'aaaaaeeeeiiiiooooouuuucn') gin_trgm_ops",
      using: :gin, name: "index_cards_on_normalized_title_trgm"
  end
end
