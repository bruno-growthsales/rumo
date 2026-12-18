# Subtarefas em níveis (card filho de outro card, do mesmo projeto) e início em todo card.
# O prazo (due_date) já existia para o modo tarefas e passa a valer para todos.
class AddParentAndStartsOnToCards < ActiveRecord::Migration[8.1]
  def change
    add_reference :cards, :parent, foreign_key: { to_table: :cards }, index: true
    add_column :cards, :starts_on, :date
  end
end
