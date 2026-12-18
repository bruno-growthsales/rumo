require "test_helper"

# Modo de trava do projeto e ICE por card.
class LockModeTest < ActiveSupport::TestCase
  setup do
    as users(:one)
    @project = build_project(lock_mode: "warn")
    @area = @project.areas.first
    @card = @project.cards.create!(title: "Boletos vencem", area: @area)
  end

  test "projeto novo nasce no modo aviso e o modelo Tarefas no livre" do
    assert Project.create!(name: "Novo").lock_warn?
    assert Project.create_from_template!(name: "Agenda", template: "tasks", admin: users(:one)).lock_free?
  end

  test "aviso: pular requisito pede justificativa e não move sem ela" do
    error = assert_raises(Card::ReasonRequired) { @card.move_to!(2) }
    assert_includes error.missing.map { it[:key] }, "impact"
    assert @card.reload.idea?
    assert_empty @card.activity_logs.where(what: "stage")
  end

  test "aviso: com justificativa vai direto e o que ficou para trás entra no histórico" do
    assert_equal 2, @card.move_to!(2, reason: "Urgência do cliente")
    skip_log = @card.activity_logs.find_by!(what: "stage.skip")
    assert_equal "Urgência do cliente", skip_log.to_value
    assert_includes skip_log.from_value.split(","), "impact"
    assert_includes skip_log.from_value.split(","), "kpi"
    assert_equal 1, @card.activity_logs.where(what: "stage").count
    assert @project.activity_intact?
  end

  test "livre: pula sem justificativa e ainda registra o que ficou para trás" do
    @project.update!(lock_mode: "free")
    assert_equal 3, @card.move_to!(3)
    log = @card.activity_logs.find_by!(what: "stage.skip")
    assert_nil log.to_value
    assert_includes log.from_value, "delivery"
  end

  test "sem nada faltando não há registro de pulo" do
    card = planned_card(@project)
    assert_equal 2, card.move_to!(2)
    assert_empty card.activity_logs.where(what: "stage.skip")
  end

  test "trava continua avançando uma etapa por vez" do
    @project.update!(lock_mode: "strict")
    assert_equal 0, @card.move_to!(2, reason: "Tanto faz")
    assert_empty @card.activity_logs.where(what: "stage.skip")
  end

  test "fora da trava, Em medição fecha antes do fim do período" do
    card = planned_card(@project)
    card.update_columns(stage: Card.stages[:measuring])
    card.update!(result_real: "1", hit: "hit")
    assert_empty card.reload.missing
    @project.update!(lock_mode: "strict")
    assert_equal [ "measure_over" ], card.reload.missing.map { it[:key] }
  end

  test "Executando não repete o fim da medição" do
    card = planned_card(@project)
    card.move_to!(2)
    assert_not_includes card.requirements.map { it[:key] }, "measure_end"
  end

  test "card nasce na etapa escolhida fora da trava e em Ideia na trava" do
    card = @project.create_card!({ title: "Já em execução", stage: "2" }, creator: users(:one))
    assert card.executing?
    assert_equal 2, card.activity_logs.find_by!(what: "created").to_value.to_i
    @project.update!(lock_mode: "strict")
    assert @project.create_card!({ title: "Começa do início", stage: 2 }, creator: users(:one)).idea?
  end

  test "nota do card: nil segue o projeto, e a nota só é exigida com ela ligada" do
    assert @card.scored?
    assert_includes @card.missing.map { it[:key] }, "idea_scored"
    @card.update!(ice_enabled: false)
    assert_not @card.scored?
    assert_not_includes @card.missing.map { it[:key] }, "idea_scored"

    @project.update!(prioritization: "none")
    other = @project.cards.create!(title: "Com ICE", area: @area, ice_enabled: true)
    assert other.scored?
    assert_includes other.missing.map { it[:key] }, "idea_scored"
  end

  test "mudar o ICE do card entra no histórico com valores neutros" do
    @card.update!(ice_enabled: false)
    @card.update!(ice_enabled: nil)
    logs = @card.activity_logs.where(what: "field.ice_enabled").order(:seq)
    assert_equal [ [ nil, "false" ], [ "false", nil ] ], logs.map { [ it.from_value, it.to_value ] }
  end
end
