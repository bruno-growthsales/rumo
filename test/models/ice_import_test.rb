require "test_helper"

class IceImportTest < ActiveSupport::TestCase
  setup do
    as users(:one)
    @project = build_project
  end

  test "agrupa ideias pelo problema e cria áreas novas" do
    csv = <<~CSV
      problema;área;impacto desejado;ideia;impacto;confiança;facilidade
      Pedidos se perdem;Operações;Nenhum perdido;Canal único;9;8;7
      Pedidos se perdem;Operações;;Planilha;5;6;9
      Clientes faltam;Logística nova;Mais presença;Lembrete;8;7;9
    CSV
    result = IceImport.new(@project, users(:one)).call(csv)
    assert_equal [ 2, 3, [] ], [ result.cards, result.ideas, result.errors ]
    assert_equal 2, @project.cards.find_by(title: "Pedidos se perdem").solutions.count
    assert @project.areas.exists?(name: "Logística nova")
    assert @project.activity_intact?
  end

  test "aceita cabeçalhos em inglês e vírgula" do
    csv = "problem,idea,impact,confidence,ease\nSlow quotes,Reply in 2h,9,4,5\n"
    assert_equal 1, IceImport.new(@project, users(:one)).call(csv).ideas
  end

  test "linha incompleta cancela tudo" do
    csv = "problema,ideia\nA,Ideia A\nB,\n"
    result = IceImport.new(@project, users(:one)).call(csv)
    assert_equal [ 3 ], result.errors
    assert_equal 0, @project.cards.count
  end
end
