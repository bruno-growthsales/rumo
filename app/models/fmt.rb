# Formatação curta de datas no idioma atual: "8 dez", "8 Dec", "8 dic".
module Fmt
  module_function

  def date(value)
    return "" if value.blank?
    d = value.is_a?(String) ? Date.parse(value) : value.to_date
    "#{d.day} #{I18n.t('date.abbr_month_names')[d.month].to_s.delete('.').downcase}"
  end

  def range(a, b)
    return date(b) if a.blank? || a == b
    return I18n.t("fmt.since", date: date(a)) if b.blank?
    I18n.t("fmt.range", from: date(a), to: date(b))
  end
end
