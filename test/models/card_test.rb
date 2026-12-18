require "test_helper"

class CardTest < ActiveSupport::TestCase
  setup do
    as users(:one)
    @project = build_project
    @area = @project.areas.first
  end

  test "ideia só avança com uma ideia com nota" do
    card = @project.cards.create!(title: "Boletos vencem", impact: "Receber em dia", area: @area)
    assert_includes card.missing.map { _1[:key] }, "idea_scored"
    assert_equal 0, card.move_to!(1)

    card.solutions.create!(title: "Avisar por mensagem", impact: 8, confidence: 8, ease: 8)
    assert_equal 1, card.reload.move_to!(1)
  end

  test "planejamento exige responsável e prazo em cada subtarefa vinda de ideia" do
    card = planned_card(@project)
    assert_empty card.missing

    card.children.first.update!(owner: nil)
    assert_includes card.reload.missing.map { _1[:key] }, "solutions_owner_due"
  end

  test "planejamento exige usar uma ideia; subtarefa comum não conta" do
    card = planned_card(@project)
    card.children.first.cancel!("Mudou o plano")
    assert_not card.solutions.first.reload.in_use, "a ideia volta para a lista"
    card.add_subtask!(title: "Outra coisa", owner_id: users(:one).id, due_date: Date.current + 2)
    assert_includes card.reload.missing.map { _1[:key] }, "choose_solution"
  end

  test "o prazo da subtarefa de ideia pode vir das subtarefas dela" do
    card = planned_card(@project)
    sub = card.children.first
    sub.update!(due_date: nil)
    sub.add_subtask!(title: "Mapear canais", due_date: Date.current + 3)
    assert_equal Date.current + 3, sub.reload.due_on
    assert_empty card.reload.missing
  end

  test "avança uma etapa por vez e para na trava" do
    card = planned_card(@project)
    assert_equal 2, card.move_to!(4), "para em Executando: falta concluir e registrar a entrega"
    assert_includes card.missing.map { _1[:key] }, "delivery"
  end

  test "voltar de etapa não tem trava" do
    card = planned_card(@project)
    card.move_to!(2)
    assert_equal 0, card.move_to!(0)
  end

  test "medição só fecha depois do fim do período" do
    card = planned_card(@project)
    card.move_to!(2)
    card.children.first.check!(true)
    card.update!(delivery: "Formulário no ar")
    assert_equal 3, card.reload.move_to!(3)
    card.update!(result_real: "1", hit: "hit")
    assert_equal [ "measure_over" ], card.missing.map { _1[:key] }
    assert_empty card.missing(card.measure_end)
  end

  test "cancelar guarda o motivo e reabrir volta para Ideia" do
    card = @project.cards.create!(title: "Atender 24h", area: @area)
    card.cancel!("Sem equipe")
    assert card.canceled?
    assert_equal "Sem equipe", card.cancel_reason
    card.reopen!
    assert card.reload.idea?
  end

  test "desfazer o cancelamento volta para a etapa de antes, pelo histórico" do
    card = planned_card(@project)
    card.cancel!("Sem verba")
    assert_equal 1, card.stage_before_cancel
    card.reopen!(to: card.stage_before_cancel)
    assert card.reload.planning?
    assert_equal [ "5", "1" ], card.activity_logs.reorder(:seq).last.then { [ _1.from_value, _1.to_value ] }
    assert @project.activity_intact?
  end

  test "mudanças de campo vão para o histórico com chave e valores neutros" do
    card = @project.cards.create!(title: "Atender 24h", area: @area)
    other = @project.areas.second
    card.update!(area: other)
    log = card.activity_logs.order(:seq).last
    assert_equal "field.area_id", log.what
    assert_equal @area.name, log.from_value
    assert_equal other.name, log.to_value
    assert_equal "Ana Souza", log.actor_name
  end

  test "não aceita responsável, área ou card de origem de fora do projeto" do
    card = @project.cards.create!(title: "Atender 24h", area: @area)
    stranger = User.create!(name: "Fora", email_address: "fora@example.com", password: "password123")
    other = build_project(admin: users(:two))

    assert_not card.update(owner: stranger)
    assert_not card.reload.update(area: other.areas.first)
    assert_not card.reload.update(origin_card: other.cards.create!(title: "Alheio", area: other.areas.first))
    assert card.reload.update(owner: users(:one))
  end

  test "etapa e datas vão para o histórico em formato neutro" do
    card = planned_card(@project)
    log = card.activity_logs.where(what: "stage").order(:seq).last
    assert_equal [ "0", "1" ], [ log.from_value, log.to_value ]
    assert_equal (Date.current + 30).iso8601, card.activity_logs.where(what: "field.measure_end").last.to_value
  end

  test "texto do que falta sai no idioma atual" do
    card = @project.cards.create!(title: "X")
    I18n.with_locale(:en) { assert_includes card.missing_text, "desired impact" }
    I18n.with_locale(:es) { assert_includes card.missing_text, "impacto deseado" }
  end
end
