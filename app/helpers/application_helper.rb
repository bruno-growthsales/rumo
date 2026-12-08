module ApplicationHelper
  def deadline_text(days)
    return t("notices.due_today") if days.zero?
    days.negative? ? t("notices.overdue", count: -days) : t("notices.due_in", count: days)
  end
end
