require "test_helper"

# Tela de metas (/metas): qualquer membro lê; só strategist edita; ações levam a origem "strategy".
class ObjectivesControllerTest < ActionDispatch::IntegrationTest
  VIA = { "X-Rumo-Via" => "strategy" }.freeze

  setup do
    @project = build_project(admin: users(:one), leitor: users(:two))
    @card = @project.cards.create!(title: "Lembrete de reunião", area: @project.areas.first)
    @objective = Objective.create!(title: "1.000 clientes pagantes")
    @metric = @objective.metrics.create!(name: "Clientes pagantes", start_value: 320, target_value: 1000)
    Current.reset
  end

  test "quem não é membro de projeto nenhum não vê as metas" do
    sign_in_as User.create!(name: "Fora", email_address: "fora@example.com", password: "password123")
    get objectives_path
    assert_redirected_to new_project_path
  end

  test "membro lê a lista e o painel, sem poder editar" do
    sign_in_as users(:two)
    get objectives_path
    assert_response :success
    props = inertia_props
    assert_equal "strategy/index", inertia_page["component"]
    assert_not props["strategy"]["canEdit"]
    assert_equal [ "1.000 clientes pagantes" ], props["strategy"]["withoutPillar"].map { it["title"] }

    get objective_path(@objective)
    assert_equal "Clientes pagantes", inertia_props["objective"]["metrics"].first["name"]
    assert_equal 680.0, inertia_props["objective"]["metrics"].first["remaining"]

    patch objective_path(@objective), params: { objective: { title: "Outro" } }, headers: VIA
    assert_equal "1.000 clientes pagantes", @objective.reload.title
    post metric_readings_path(@metric), params: { reading: { value: 400 } }, headers: VIA
    assert_empty @metric.readings
  end

  test "strategist cria pilar, objetivo, métrica, leitura e liga iniciativa" do
    users(:one).update!(strategist: true)
    sign_in_as users(:one)
    post pillars_path, params: { pillar: { name: "Crescimento" } }, headers: VIA
    pillar = Pillar.find_by!(name: "Crescimento")
    post objectives_path, params: { objective: { title: "Margem de 30%", pillar_id: pillar.id, owner_id: users(:two).id } }, headers: VIA
    objective = Objective.find_by!(title: "Margem de 30%")
    assert_equal [ pillar, users(:two) ], [ objective.pillar, objective.owner ]

    post metrics_path, params: { metric: { name: "Margem", unit: "%", start_value: "20", target_value: "30", objective_id: objective.id, parent_id: "" } }, headers: VIA
    margin = objective.metrics.sole
    post metrics_path, params: { metric: { name: "Desconto médio", target_value: "5", direction: "down", parent_id: margin.id } }, headers: VIA
    lever = margin.children.sole
    assert_equal objective.id, lever.objective_id

    post metric_readings_path(margin), params: { reading: { value: "22.5", read_on: Date.current.iso8601 } }, headers: VIA
    assert_equal 22.5, margin.reload.current_value
    assert_equal "strategy", margin.readings.last.via

    post card_metrics_path, params: { card_id: @card.id, metric_id: lever.id }, headers: VIA
    assert_equal [ @card ], lever.reload.cards
    patch objective_path(objective), params: { objective: { status: "at_risk" } }, headers: VIA
    assert_equal "at_risk", objective.reload.status
    assert_equal "strategy", StrategyLog.find_by(what: "objective.field.status").via
    assert StrategyLog.intact?
  end

  test "erro de validação volta para o formulário" do
    users(:one).update!(strategist: true)
    sign_in_as users(:one)
    post metrics_path, params: { metric: { name: "", target_value: "", objective_id: @objective.id } }, headers: VIA
    assert_response :redirect
    assert_equal 1, @objective.metrics.count
  end

  test "objetivo com leituras não é removido" do
    users(:one).update!(strategist: true)
    @metric.record!(value: 400)
    sign_in_as users(:one)
    delete objective_path(@objective), headers: VIA
    assert Objective.exists?(@objective.id)
  end

  test "propostas: aceitar item, descartar item e desfazer lote" do
    users(:one).update!(strategist: true)
    a = Objective.create!(title: "Proposta A", proposed: true, batch_id: "b1")
    b = Objective.create!(title: "Proposta B", proposed: true, batch_id: "b1")
    c = Objective.create!(title: "Proposta C", proposed: true, batch_id: "b2")
    sign_in_as users(:one)
    post proposals_accept_path, params: { kind: "objective", id: a.id }, headers: VIA
    assert_not a.reload.proposed?
    post proposals_discard_path, params: { kind: "objective", id: c.id }, headers: VIA
    assert_not Objective.exists?(c.id)
    post proposals_undo_path, params: { batch_id: "b1" }, headers: VIA
    assert_not Objective.exists?(b.id)
    assert Objective.exists?(a.id)
  end

  test "leitor não vê propostas" do
    Objective.create!(title: "Proposta", proposed: true, batch_id: "b1")
    sign_in_as users(:two)
    get objectives_path
    assert_equal [ "1.000 clientes pagantes" ], inertia_props["strategy"]["withoutPillar"].map { it["title"] }
    assert_empty inertia_props["strategy"]["pendingBatches"]
  end

  test "dono do objetivo lança leitura sem ser strategist" do
    @objective.update!(owner: users(:two))
    sign_in_as users(:two)
    post metric_readings_path(@metric), params: { reading: { value: 400 } }, headers: VIA
    assert_equal 400, @metric.reload.current_value
  end

  test "metas mantêm o projeto que estava aberto (ou Todos os projetos) no seletor e no menu" do
    outro = build_project(admin: users(:one)).tap { it.update!(name: "Aaa primeiro por nome") }
    sign_in_as users(:one)
    get project_path(@project)
    get objectives_path
    assert_equal [ @project.id, false ], inertia_props.values_at("projectId", "allProjects")
    get objective_path(@objective)
    assert_equal @project.id, inertia_props["projectId"]

    get all_projects_path
    get objectives_path
    assert inertia_props["allProjects"]

    get project_path(outro)
    get objectives_path
    assert_equal [ outro.id, false ], inertia_props.values_at("projectId", "allProjects")
  end
end
