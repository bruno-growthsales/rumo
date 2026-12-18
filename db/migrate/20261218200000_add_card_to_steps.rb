# Passos direto no card (checklist da tarefa ou subtarefa), além dos passos das soluções.
# Cada passo pertence a exatamente um dos dois.
class AddCardToSteps < ActiveRecord::Migration[8.1]
  def change
    add_reference :steps, :card, foreign_key: true, null: true
    change_column_null :steps, :solution_id, true
    add_check_constraint :steps, "num_nonnulls(card_id, solution_id) = 1", name: "steps_card_or_solution"
  end
end
