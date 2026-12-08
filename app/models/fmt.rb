# Formatação curta usada em toda a interface e no histórico: "8 dez", "3 a 9 dez".
module Fmt
  MONTHS = %w[jan fev mar abr mai jun jul ago set out nov dez].freeze

  module_function

  def date(value)
    return "" if value.blank?
    d = value.is_a?(String) ? Date.parse(value) : value.to_date
    "#{d.day} #{MONTHS[d.month - 1]}"
  end

  def range(a, b)
    return date(b) if a.blank? || a == b
    return "desde #{date(a)}" if b.blank?
    return "#{a.day} a #{date(b)}" if a.year == b.year && a.month == b.month
    "#{date(a)} a #{date(b)}"
  end

  def plural(n, one, many) = "#{n} #{n == 1 ? one : many}"
end
