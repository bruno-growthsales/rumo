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

class IceImportMappingTest < ActiveSupport::TestCase
  MESSY = <<~CSV
    Dor do cliente;Sugestão;Nota impacto;Certeza;Esforço;Categoria
    Pedidos se perdem;Canal único;9;8;3;must
    Pedidos se perdem;Planilha;5;6;1,5;could
  CSV

  setup do
    as users(:one)
    @project = build_project(admin: users(:one))
  end

  test "campos dos outros métodos entram pelo nome" do
    csv = "problema,ideia,alcance,esforço,urgência,redução de risco,moscow\nA,Ideia,1.500,2,7,4,Must have\n"
    assert_equal 1, IceImport.new(@project, users(:one)).call(csv).ideas
    sol = @project.cards.find_by!(title: "A").solutions.first
    assert_equal [ 1500, BigDecimal("2"), 7, 4, "must" ], [ sol.reach, sol.effort, sol.urgency, sol.risk_reduction, sol.moscow ]
  end

  test "sem IA a prévia mostra o que bateu pelo nome e não grava nada" do
    preview = IceImport.new(@project, users(:one)).preview(MESSY)
    assert_equal({ "effort" => "Esforço" }, preview[:mapping])
    assert_equal [ "auto", false, nil, 2 ], preview.values_at(:source, :aiAvailable, :aiError, :rows)
    assert_equal "Canal único", preview[:sample][0][1]
    assert_equal 0, @project.cards.count
    assert_equal 0, AiUsage.count
  end

  test "projeto desligado não chama a IA na prévia" do
    enable_ai!("{\"problem\": \"Dor do cliente\"}")
    IceImport.new(@project, users(:one)).preview(MESSY)
    assert_empty Ai.client.calls
  end

  test "com IA a prévia traz o mapeamento proposto e registra o uso" do
    enable_ai!("Aqui está: {\"problem\": \"Dor do cliente\", \"idea\": \"Sugestão\", \"impact\": \"Nota impacto\", \"confidence\": \"Certeza\", \"moscow\": \"Categoria\", \"ease\": \"Não existe\", \"bobagem\": \"Certeza\"}")
    @project.update!(ai_enabled: true)
    preview = IceImport.new(@project, users(:one)).preview(MESSY)
    assert_equal "ai", preview[:source]
    assert_equal({ "problem" => "Dor do cliente", "idea" => "Sugestão", "impact" => "Nota impacto", "confidence" => "Certeza", "moscow" => "Categoria", "effort" => "Esforço" }, preview[:mapping])
    assert_includes Ai.client.calls.last[:messages].last[:content], "Dor do cliente"
    assert_equal 1, @project.ai_usages.where(task: "import_mapping").count
    assert_equal 0, @project.cards.count
  end

  test "IA sem limite ou com falha: prévia continua para mapear à mão" do
    enable_ai!(RuntimeError.new("fora do ar"))
    @project.update!(ai_enabled: true)
    assert_equal [ "auto", "failed" ], IceImport.new(@project, users(:one)).preview(MESSY).values_at(:source, :aiError)
    @project.update!(ai_monthly_limit_cents: 0)
    assert_equal "over_budget", IceImport.new(@project, users(:one)).preview(MESSY)[:aiError]
  end

  test "importa com o mapeamento conferido e ignora o que não existe" do
    mapping = { "problem" => "Dor do cliente", "idea" => "Sugestão", "impact" => "Nota impacto", "confidence" => "Certeza", "effort" => "Esforço", "moscow" => "Categoria", "area" => "Inventada" }
    result = IceImport.new(@project, users(:one)).call(MESSY, mapping:)
    assert_equal [ 1, 2, [] ], [ result.cards, result.ideas, result.errors ]
    sol = @project.cards.find_by!(title: "Pedidos se perdem").solutions.find_by!(title: "Planilha")
    assert_equal [ 5, 6, 0, BigDecimal("1.5"), "could" ], [ sol.impact, sol.confidence, sol.ease, sol.effort, sol.moscow ]
    assert @project.activity_intact?
  end
end
