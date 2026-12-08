require "test_helper"

class IceTest < ActiveSupport::TestCase
  test "média dos três critérios" do
    assert_equal 8.0, Ice.score([ 8, 8, 8 ])
    assert_equal 6.67, Ice.score([ 9, 4, 7 ])
  end

  test "produto I × C × F" do
    assert_equal 504, Ice.score([ 9, 8, 7 ], "produto")
  end

  test "sem as três notas, não há nota" do
    assert_equal 0, Ice.score([ 9, 0, 7 ])
    assert_equal "–", Ice.format(0)
  end

  test "decisão pelos limites de cada modo" do
    assert_equal "Iniciar", Ice.priority(7.0)
    assert_equal "Aguardar", Ice.priority(5.5)
    assert_equal "Não fazer", Ice.priority(4.9)
    assert_equal "Sem nota", Ice.priority(0)
    assert_equal "Iniciar", Ice.priority(500, "produto")
    assert_equal "Aguardar", Ice.priority(250, "produto")
  end

  test "texto do histórico" do
    assert_equal "8 · 8 · 8 = 8,0", Ice.text([ 8, 8, 8 ])
    assert_equal "9 × 8 × 7 = 504", Ice.text([ 9, 8, 7 ], "produto")
  end
end
