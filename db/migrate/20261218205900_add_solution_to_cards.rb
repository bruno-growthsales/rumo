# Subtarefa que nasceu de uma ideia ("Usar"): guarda a ideia de origem (e com ela a nota ICE).
class AddSolutionToCards < ActiveRecord::Migration[8.1]
  def change
    add_reference :cards, :solution, foreign_key: true, null: true
  end
end
