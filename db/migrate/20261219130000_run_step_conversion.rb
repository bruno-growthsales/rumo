# Passos e soluções em uso viram subtarefas (cards filhos). A regra ficava em
# StepConversion (app/models), que saiu junto com o modelo Step e a tabela steps
# (20261220210000_drop_steps): sem ela, esta migração não faz nada. Rodar de novo
# também não faz nada.
#
# Não tem volta automática: cada card criado leva registros no ActivityLog, que só
# acrescenta. Para voltar, restaure o backup de antes da migração.
class RunStepConversion < ActiveRecord::Migration[8.1]
  def up
    return unless defined?(StepConversion)
    ActiveRecord::Base.descendants.each(&:reset_column_information)
    StepConversion.run!
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "os cards criados têm histórico (ActivityLog só acrescenta); restaure o backup"
  end
end
