class NotificationPreference < ApplicationRecord
  KINDS = {
    "prazo" => [ "Prazos", "Atraso ou vencimento em até 3 dias" ],
    "falta" => [ "Pendência nos meus cards", "Solução em uso sem responsável ou prazo" ],
    "resp" => [ "Novo responsável", "Quando colocam você em um card, solução ou passo" ],
    "etapa" => [ "Mudança de etapa", "Nos cards em que você participa" ],
    "trava" => [ "Solução travada", "Nas suas soluções e cards" ],
    "medicao" => [ "Fim da medição", "Hora de registrar o resultado" ]
  }.freeze

  belongs_to :user
  validates :kind, inclusion: { in: KINDS.keys }, uniqueness: { scope: :user_id }
end
