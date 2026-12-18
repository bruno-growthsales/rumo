require "test_helper"

# Tempo digitado como se fala vira minutos; o que não dá pra ler vira nil.
class DurationTest < ActiveSupport::TestCase
  test "lê minutos, horas, horas e minutos e decimais com vírgula ou ponto" do
    {
      "45min" => 45, "45m" => 45, "90m" => 90, "1h30" => 90, "1h 30min" => 90, "1H30M" => 90,
      "1,5h" => 90, "1.5" => 90, "2" => 120, "2h" => 120, "1:30" => 90, " 10 min " => 10, "0,25" => 15
    }.each { |text, minutes| assert_equal minutes, Duration.minutes(text), text }
  end

  test "recusa o que não é tempo" do
    [ "", "abc", "1h70", "h", "-1", "1,5,0", "1:75", "10 dias" ].each { assert_nil Duration.minutes(it), it }
  end

  test "horas com duas casas voltam aos minutos exatos" do
    assert_equal BigDecimal("1.33"), Duration.hours("1h20")
    assert_equal 80, (Duration.hours("1h20") * 60).round
    assert_equal BigDecimal("0.75"), Duration.hours("45min")
  end
end
