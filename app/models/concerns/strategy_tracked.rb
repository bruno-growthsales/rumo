# Itens das metas: toda mudança vai para o histórico da empresa (StrategyLog) e avisa as
# telas abertas. O "what" é uma chave ("objective.created", "metric.field.target_value");
# os valores são neutros e o cliente traduz.
module StrategyTracked
  extend ActiveSupport::Concern

  included do
    inertia_broadcasts_to ->(_) { Strategy::STREAM }
    after_create { log!(try(:proposed?) ? "proposed" : "created", to: log_detail) }
    after_update :log_changes
    after_destroy { log!("removed", to: log_detail) }
  end

  def log_label = try(:title) || try(:name)
  def log_detail = nil

  private
    def log!(event, from: nil, to: nil)
      StrategyLog.record!(subject: self, what: "#{self.class.name.underscore}.#{event}", from:, to:)
    end

    def log_changes
      log!("accepted", to: log_detail) if saved_change_to_attribute?(:proposed) && !self[:proposed]
      (saved_changes.keys & self.class::TRACKED).each do |field|
        before, after = saved_changes[field].map { |v| neutral(field, v) }
        log!("field.#{field}", from: before, to: after) unless before == after
      end
    end

    # Nomes no lugar de ids, datas ISO, números sem ".0".
    def neutral(field, value)
      case value
      when nil then nil
      when BigDecimal, Float then Strategy.num(value)
      when Date then value.iso8601
      else
        case field
        when "owner_id" then User.find_by(id: value)&.name
        when "pillar_id" then Pillar.find_by(id: value)&.name
        when "objective_id" then Objective.find_by(id: value)&.title
        when "parent_id" then Metric.find_by(id: value)&.name
        else value.to_s
        end
      end
    end
end
