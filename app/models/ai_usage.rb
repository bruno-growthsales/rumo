# Uma chamada à IA, para conferir consumo e aplicar o limite do mês (Ai::Budget).
class AiUsage < ApplicationRecord
  belongs_to :project
  belongs_to :user, optional: true

  validates :task, inclusion: { in: Ai::USAGE_TASKS }
  validates :model, presence: true
end
