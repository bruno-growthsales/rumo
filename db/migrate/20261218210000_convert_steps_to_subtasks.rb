# Passos e soluções em uso viram subtarefas (cards filhos). A regra fica em
# StepConversion (app/models), testada à parte; a tabela steps fica vazia e sai
# num PR futuro junto com o modelo Step (aí esta migração vira no-op).
#
# Não tem volta automática: cada card criado leva registros no ActivityLog, que só
# acrescenta (não dá para apagar os cards sem mexer no histórico). Para voltar, restaure
# o backup de antes da migração.
class ConvertStepsToSubtasks < ActiveRecord::Migration[8.1]
  def up
    return unless defined?(StepConversion)
    StepConversion.run!
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "os cards criados têm histórico (ActivityLog só acrescenta); restaure o backup"
  end
end
