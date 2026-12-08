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
    assert_equal "", Ice.raw([ 9, 0, 7 ])
  end

  test "decisão pelos limites de cada modo" do
    assert_equal "start", Ice.decision(7.0)
    assert_equal "wait", Ice.decision(5.5)
    assert_equal "skip", Ice.decision(4.9)
    assert_equal "none", Ice.decision(0)
    assert_equal "start", Ice.decision(500, "produto")
    assert_equal "wait", Ice.decision(250, "produto")
  end

  test "valor neutro para o histórico" do
    assert_equal "8·8·8", Ice.raw([ 8, 8, 8 ])
  end
end
