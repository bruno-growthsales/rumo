require "test_helper"
require Rails.root.join("db/migrate/20261219100000_add_prioritization")

class PrioritizationTest < ActiveSupport::TestCase
  setup do
    as users(:one)
    @project = build_project(admin: users(:one), colaborador: users(:two))
    @area = @project.areas.first
    @card = @project.cards.create!(title: "Pedidos se perdem", impact: "Nenhum perdido", area: @area)
  end

  def values(impact: 0, confidence: 0, ease: 0, reach: nil, effort: nil, urgency: nil, risk_reduction: nil, moscow: nil) =
    { impact:, confidence:, ease:, reach:, effort:, urgency:, risk_reduction:, moscow: }

  # Métodos

  test "ICE: mesma nota e decisão do Ice, nos dois modos" do
    v = values(impact: 9, confidence: 8, ease: 7)
    assert_equal Ice.score([ 9, 8, 7 ]), Prioritization.score("ice", v)
    assert_equal 504, Prioritization.score("ice", v, mode: "produto")
    assert_equal "start", Prioritization.decision("ice", v)
    assert_equal "start", Prioritization.decision("ice", v, mode: "produto")
    assert_equal "9·8·7", Prioritization.raw("ice", v)
  end

  test "RICE: alcance × impacto × confiança (%) ÷ esforço; zero com campo faltando" do
    assert_equal 1400.0, Prioritization.score("rice", values(reach: 500, impact: 8, confidence: 7, effort: 2))
    assert_equal 112.0, Prioritization.score("rice", values(reach: 100, impact: 4, confidence: 7, effort: 2.5))
    assert_equal 0, Prioritization.score("rice", values(impact: 8, confidence: 7, effort: 2)), "sem alcance"
    assert_equal 0, Prioritization.score("rice", values(reach: 500, impact: 8, confidence: 7)), "sem esforço"
    assert_equal 0, Prioritization.score("rice", values(reach: 500, impact: 8, effort: 2)), "sem confiança"
    assert_equal "500·8·7·2", Prioritization.raw("rice", values(reach: 500, impact: 8, confidence: 7, effort: 2))
    assert_equal "100·4·7·2.5", Prioritization.raw("rice", values(reach: 100, impact: 4, confidence: 7, effort: 2.5))
    assert_equal "", Prioritization.raw("rice", values(impact: 8, confidence: 7, ease: 6))
    assert_equal "none", Prioritization.decision("rice", values(impact: 8, confidence: 7), cuts: [ 10, 5 ])
    assert_equal "start", Prioritization.decision("rice", values(reach: 10, impact: 8, confidence: 7, effort: 1)), "sozinha no projeto"
  end

  test "RICE: decisão pela posição (terço de cima começa, meio espera, de baixo descarta)" do
    cuts = Prioritization.rank_cuts([ 900, 600, 300, 0 ])
    assert_equal [ 900, 600 ], cuts
    v = ->(reach) { values(reach:, impact: 10, confidence: 10, effort: 10) }
    assert_equal %w[start wait skip], [ 900, 600, 300 ].map { Prioritization.decision("rice", v.(it), cuts:) }
    assert_equal [ 5, 5 ], Prioritization.rank_cuts([ 5 ]), "uma ideia só começa"
    assert_equal [ 8, 8 ], Prioritization.rank_cuts([ 8, 8, 8, 1 ]), "notas iguais ficam com a mesma decisão"
    assert_nil Prioritization.rank_cuts([ 0, 0 ])
  end

  test "matriz: impacto × facilidade, corte em 6, quadrantes e decisões" do
    {
      [ 8, 7 ] => [ "quick_win", "start" ], [ 8, 3 ] => [ "big_bet", "wait" ],
      [ 4, 9 ] => [ "filler", "wait" ], [ 3, 2 ] => [ "avoid", "skip" ], [ 6, 6 ] => [ "quick_win", "start" ]
    }.each do |(impact, ease), (quadrant, decision)|
      v = values(impact:, ease:, confidence: 0)
      assert_equal impact * ease, Prioritization.score("matrix", v), "confiança não entra"
      assert_equal [ quadrant, decision ], [ Prioritization.quadrant(v), Prioritization.decision("matrix", v) ]
    end
    assert_equal 0, Prioritization.score("matrix", values(impact: 8))
    assert_equal [ nil, "none", "" ], [ Prioritization.quadrant(values(impact: 8)), Prioritization.decision("matrix", values(impact: 8)), Prioritization.raw("matrix", values(impact: 8)) ]
    assert_equal "8·6", Prioritization.raw("matrix", values(impact: 8, ease: 6, confidence: 3))
  end

  test "WSJF: (valor + urgência + redução de risco) ÷ tamanho; zero com campo faltando" do
    v = values(impact: 8, urgency: 6, risk_reduction: 3, effort: 2)
    assert_equal 8.5, Prioritization.score("wsjf", v)
    assert_equal 5.7, Prioritization.score("wsjf", values(impact: 8, urgency: 6, risk_reduction: 3, effort: 3))
    assert_equal 0, Prioritization.score("wsjf", values(impact: 8, risk_reduction: 3, effort: 2)), "sem urgência"
    assert_equal 0, Prioritization.score("wsjf", values(impact: 8, urgency: 6, effort: 2)), "sem redução de risco"
    assert_equal 0, Prioritization.score("wsjf", values(urgency: 6, risk_reduction: 3, effort: 2)), "sem valor"
    assert_equal 0, Prioritization.score("wsjf", values(impact: 8, urgency: 6, risk_reduction: 3)), "sem tamanho"
    assert_equal "8·6·3·2", Prioritization.raw("wsjf", v)
    assert_equal "8·6·3·0.5", Prioritization.raw("wsjf", v.merge(effort: 0.5))
    assert_equal "", Prioritization.raw("wsjf", values(impact: 8, confidence: 7, ease: 6))
    assert_equal "none", Prioritization.decision("wsjf", values(impact: 8), cuts: [ 10, 5 ])
    assert_equal "start", Prioritization.decision("wsjf", v), "sozinha no projeto"
    cuts = Prioritization.rank_cuts([ 9, 6, 3 ])
    assert_equal %w[start wait skip], [ 9, 6, 3 ].map { Prioritization.decision("wsjf", values(impact: it, urgency: it, risk_reduction: it, effort: 3), cuts:) }
  end

  test "MoSCoW: categoria sem nota, decisão pela categoria e ordem must > should > could > wont" do
    assert_equal [ 4, 3, 2, 1, 0 ], [ "must", "should", "could", "wont", nil ].map { Prioritization.score("moscow", values(moscow: it)) }
    assert_equal %w[start wait wait skip none], [ "must", "should", "could", "wont", nil ].map { Prioritization.decision("moscow", values(moscow: it)) }
    assert_equal [ "must", "" ], [ Prioritization.raw("moscow", values(moscow: "must")), Prioritization.raw("moscow", values(impact: 9, confidence: 9, ease: 9)) ]
  end

  test "WSJF no projeto: decisão pela posição entre as ideias dos cards abertos" do
    @project.update!(prioritization: "wsjf")
    other = @project.cards.create!(title: "Outro", area: @area)
    a = @card.add_solution!(title: "A", impact: 9, urgency: 9, risk_reduction: 9, effort: 1)
    b = other.add_solution!(title: "B", impact: 6, urgency: 6, risk_reduction: 6, effort: 1)
    c = other.add_solution!(title: "C", impact: 3, urgency: 3, risk_reduction: 3, effort: 1)
    project = Project.find(@project.id)
    assert_equal %w[start wait skip], [ a, b, c ].map { project.decision_of(it.values) }
    assert_equal({ method: "wsjf", mode: project.ice_mode, cuts: [ 27.0, 18.0 ] }, project.prio_payload)
    assert_equal 27.0, @card.reload.score
  end

  test "MoSCoW no projeto: a melhor ideia é a de categoria mais forte; empate fica com a primeira da ordem manual" do
    @project.update!(prioritization: "moscow")
    first = @card.add_solution!(title: "Primeira", moscow: "should")
    second = @card.add_solution!(title: "Segunda", moscow: "should")
    @card.add_solution!(title: "Terceira", moscow: "could")
    assert_equal [ first, 3, "wait" ], [ @card.reload.best_solution, @card.score, @card.decision ]
    second.update!(moscow: "must")
    assert_equal [ second, 4, "start" ], [ @card.reload.best_solution, @card.score, @card.decision ]
    assert_not Solution.new(card: @card, title: "X", moscow: "talvez").valid?
    assert_nil @card.solutions.create!(title: "Vazia", moscow: "").moscow, "categoria vazia é sem categoria"
  end

  test "a trava da Ideia no WSJF e no MoSCoW pede os campos do método" do
    sol = @card.add_solution!(title: "Canal único", impact: 9, confidence: 8, ease: 7)
    blocked = ->(card) { card.reload.missing.map { it[:key] }.include?("idea_scored") }
    @project.update!(prioritization: "wsjf")
    assert blocked.(@card), "WSJF sem urgência, redução de risco e tamanho"
    sol.update!(urgency: 5, risk_reduction: 2, effort: 3)
    assert_not blocked.(@card)
    @project.update!(prioritization: "moscow")
    assert blocked.(@card), "MoSCoW sem categoria"
    sol.update!(moscow: "wont")
    assert_not blocked.(@card), "agora não também é categoria definida"
  end

  test "editar a ideia registra WSJF e MoSCoW com valores neutros" do
    sol = @card.add_solution!(title: "Canal único", impact: 8)
    @project.update!(prioritization: "wsjf")
    sol.reload.update_logged!(urgency: 6, risk_reduction: 3, effort: 2)
    @project.update!(prioritization: "moscow")
    sol.reload.update_logged!(moscow: "must")
    sol.reload.update_logged!(moscow: "could")
    logs = @card.activity_logs.where(what: %w[solution.wsjf solution.moscow]).order(:seq).map { [ it.what, it.from_value, it.to_value ] }
    assert_equal [ [ "solution.wsjf", nil, "8·6·3·2" ], [ "solution.moscow", nil, "must" ], [ "solution.moscow", "must", "could" ] ], logs
    assert @project.activity_intact?
  end

  # No projeto

  test "a trava da Ideia vale nos três métodos e some sem priorização" do
    sol = @card.add_solution!(title: "Canal único", impact: 9, confidence: 8, ease: 7)
    blocked = ->(card) { card.reload.missing.map { it[:key] }.include?("idea_scored") }
    assert_not blocked.(@card), "ICE com as três notas"

    @project.update!(prioritization: "rice")
    assert blocked.(@card), "RICE sem alcance e esforço"
    sol.update!(reach: 200, effort: 1.5)
    assert_not blocked.(@card)

    @project.update!(prioritization: "matrix")
    sol.update!(ease: 0)
    assert blocked.(@card), "matriz sem facilidade"
    sol.update!(ease: 4, confidence: 0)
    assert_not blocked.(@card), "matriz não usa a confiança"

    @project.update!(prioritization: "none")
    sol.update!(impact: 0)
    assert_not blocked.(@card), "sem priorização, nada de nota exigida"
  end

  test "trocar o método não apaga as notas e entra no histórico com as chaves" do
    sol = @card.add_solution!(title: "Canal único", impact: 8, confidence: 7, ease: 6, reach: 500, effort: 2)
    assert_equal 7.0, @card.reload.score
    @project.update!(prioritization: "rice")
    assert_equal 1400.0, @card.reload.score
    assert_equal "start", @card.decision, "única ideia com nota fica no terço de cima"
    @project.update!(prioritization: "matrix")
    assert_equal [ 48, "quick_win", "start" ], [ @card.reload.score, sol.reload.quadrant, sol.decision ]
    @project.update!(prioritization: "ice")
    assert_equal [ 8, 7, 6, 500, 2 ], sol.reload.values.values_at(:impact, :confidence, :ease, :reach, :effort).map(&:to_i)

    logs = @project.activity_logs.where(what: "project.prioritization").map { [ it.from_value, it.to_value, it.card_id, it.via ] }
    assert_equal [ [ "ice", "rice", nil, nil ], [ "rice", "matrix", nil, nil ], [ "matrix", "ice", nil, nil ] ], logs
    assert @project.activity_intact?
    assert @project.reload.ice_enabled
    @project.update!(prioritization: "none")
    assert_not @project.reload.ice_enabled, "ice_enabled acompanha até sair"
  end

  test "RICE: a decisão de cada ideia vem da posição entre as ideias dos cards abertos do projeto" do
    @project.update!(prioritization: "rice")
    other = @project.cards.create!(title: "Outro", area: @area)
    a = @card.add_solution!(title: "A", impact: 10, confidence: 10, reach: 900, effort: 1)
    b = other.add_solution!(title: "B", impact: 10, confidence: 10, reach: 600, effort: 1)
    c = other.add_solution!(title: "C", impact: 10, confidence: 10, reach: 300, effort: 1)
    project = Project.find(@project.id)
    assert_equal %w[start wait skip], [ a, b, c ].map { project.decision_of(it.values) }
    assert_equal({ method: "rice", mode: project.ice_mode, cuts: [ 9000.0, 6000.0 ] }, project.prio_payload)

    other.cancel!("fora")
    project = Project.find(@project.id)
    assert_equal "start", project.decision_of(a.values), "card cancelado sai da conta"
  end

  test "editar a ideia registra a nota no método do projeto, com valores neutros" do
    sol = @card.add_solution!(title: "Canal único", impact: 8, confidence: 7, ease: 6)
    @project.update!(prioritization: "rice")
    sol.reload.update_logged!(reach: 500, effort: 2)
    @project.update!(prioritization: "matrix")
    sol.reload.update_logged!(ease: 5)
    logs = @card.activity_logs.where(what: %w[solution.rice solution.matrix]).order(:seq).map { [ it.what, it.from_value, it.to_value ] }
    assert_equal [ [ "solution.rice", nil, "500·8·7·2" ], [ "solution.matrix", "8·6", "8·5" ] ], logs
  end

  # Migração

  test "a migração mantém as mesmas notas e decisões dos projetos atuais" do
    off = build_project(admin: users(:one))
    off.update_columns(ice_mode: "produto")
    cards = [ @card, @project.cards.create!(title: "Sem ICE no card", area: @area, ice_enabled: false), off.cards.create!(title: "Com ICE no card", area: off.areas.first, ice_enabled: true), off.cards.create!(title: "Segue o projeto", area: off.areas.first) ]
    cards.each_with_index do |card, i|
      card.add_solution!(title: "Boa", impact: 9, confidence: 8, ease: 7 - i)
      card.add_solution!(title: "Fraca", impact: 3, confidence: 4, ease: 2)
      card.add_solution!(title: "Sem nota", impact: 5)
    end
    # Como estava antes: só ice_enabled e ice_mode; a coluna nova nasce "ice" em todos.
    Project.where(id: off.id).update_all(ice_enabled: false, prioritization: "ice")
    before = cards.map { |card| legacy(Card.find(card.id)) }

    ActiveRecord::Base.connection.execute(AddPrioritization::BACKFILL)
    after = cards.map do |card|
      card = Card.find(card.id)
      { scored: card.scored?, score: card.score, decision: card.decision, idea_scored: card.requirements.any? { it[:key] == "idea_scored" },
        ideas: card.solutions.map { [ it.score, it.decision ] } }
    end
    assert_equal before, after
    assert_equal %w[ice none], [ @project.reload.prioritization, off.reload.prioritization ]
  end

  private
    # A regra de antes da priorização por método (Ice com ice_enabled e ice_mode).
    def legacy(card)
      project = card.project
      scored = card.ice_enabled.nil? ? project.ice_enabled : card.ice_enabled
      scores = card.solutions.map { Ice.score(it.ice, project.ice_mode) }
      score = scores.max || 0
      { scored:, score:, decision: Ice.decision(score, project.ice_mode), idea_scored: scored && card.idea?,
        ideas: scores.map { [ it, Ice.decision(it, project.ice_mode) ] } }
    end
end
