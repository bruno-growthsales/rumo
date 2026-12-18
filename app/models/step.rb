# Passo antigo (item de checklist de um card ou de uma solução). Desde a lista única de
# subtarefas, todo passo virou card filho (StepConversion, migração 20261218210000) e a
# tabela fica vazia. A interface e o MCP não usam mais este modelo: sai num PR futuro,
# junto com a tabela steps e StepConversion.
class Step < ApplicationRecord
  include Assignable

  belongs_to :solution, optional: true
  belongs_to :card, optional: true

  validates :title, presence: true
end
