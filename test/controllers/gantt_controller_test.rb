require "test_helper"

# Gantt pela interface: aba Cronograma com caminho crítico e conflitos, arrastar a barra
# (PATCH /cards/:id/dates com a regra do set_dates), empurrar dependentes e permissões.
class GanttControllerTest < ActionDispatch::IntegrationTest
  VIA = { "X-Rumo-Via" => "gantt" }.freeze

  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two), lock_mode: "free")
    @d = Date.new(2027, 1, 4)
    area = @project.areas.first
    @a = @project.cards.create!(title: "Contratar fornecedor", area:, starts_on: @d, due_date: @d + 4)
    @b = @project.cards.create!(title: "Implantar sistema", area:, starts_on: @d + 5, due_date: @d + 9)
    @a.link_to!(@b, kind: "blocks")
    # Fora de Ideia: colaborador só edita o card em que participa.
    [ @a, @b ].each { it.update_columns(stage: Card.stages[:planning]) }
    Current.reset
  end

  test "aba Cronograma traz caminho crítico e conflitos junto do projeto" do
    sign_in_as users(:one)
    get project_path(@project, view: "cronograma")
    assert_response :success
    props = inertia_props
    assert_equal "cronograma", props["view"]
    assert_equal [ @a.id, @b.id ], props["project"]["gantt"]["critical"]
    assert_empty props["project"]["gantt"]["conflicts"]

    get project_path(@project)
    assert_nil inertia_props["project"]["gantt"], "só calcula na tela do Gantt"

    get all_projects_path(view: "cronograma")
    assert_equal [ @a.id, @b.id ], inertia_props["project"]["gantt"]["critical"]
  end

  test "arrastar muda as datas com origem gantt; empurrar move as sucessoras" do
    sign_in_as users(:one)
    patch dates_card_path(@a), params: { starts_on: (@d + 1).iso8601, due_date: (@d + 5).iso8601 }, headers: VIA
    assert_redirected_to project_path(@project, view: "cronograma")
    assert_equal [ @d + 1, @d + 5 ], [ @a.reload.starts_on, @a.due_date ]
    assert_equal "gantt", @a.activity_logs.find_by!(what: "field.due_date").via
    assert_equal @d + 5, @b.reload.starts_on, "sem empurrar, a sucessora fica (em conflito)"

    get project_path(@project, view: "cronograma")
    assert_equal({ "startsOn" => (@d + 6).iso8601, "dueDate" => (@d + 10).iso8601 }, inertia_props["project"]["gantt"]["conflicts"][@b.id.to_s])

    patch dates_card_path(@a), params: { due_date: (@d + 6).iso8601, push: "1" }, headers: VIA
    assert_equal [ @d + 7, @d + 11 ], [ @b.reload.starts_on, @b.due_date ]
    assert_equal "gantt", @b.activity_logs.find_by!(what: "field.starts_on").via
    assert @project.activity_intact?
  end

  test "data inválida volta como erro e nada muda" do
    sign_in_as users(:one)
    patch dates_card_path(@a), params: { starts_on: (@d + 9).iso8601, due_date: @d.iso8601 }, headers: VIA
    assert_equal @d, @a.reload.starts_on
  end

  test "sem permissão não arrasta nem empurra card alheio" do
    sign_in_as users(:two)
    patch dates_card_path(@a), params: { starts_on: (@d + 1).iso8601 }, headers: VIA
    assert_equal @d, @a.reload.starts_on

    # Colaborador edita o card em que é responsável, mas não empurra a sucessora alheia.
    @a.update!(owner: users(:two))
    patch dates_card_path(@a), params: { due_date: (@d + 8).iso8601, push: "1" }, headers: VIA
    assert_match "Implantar sistema", flash[:alert]
    assert_equal [ @d + 4, @d + 5 ], [ @a.reload.due_date, @b.reload.starts_on ], "tudo ou nada"
  end

  test "jornada do objetivo vem na página da meta" do
    users(:one).update!(strategist: false)
    as users(:one)
    objective = Objective.create!(title: "1.000 clientes pagantes")
    metric = objective.metrics.create!(name: "Clientes pagantes", start_value: 0, target_value: 1000)
    CardMetric.create!(card: @a, metric:)
    metric.record!(value: 10)
    Current.reset
    sign_in_as users(:one)
    get objective_path(objective)
    journey = inertia_props["journey"]
    assert_equal %w[card log reading].to_set, journey["events"].map { it["type"] }.to_set
    assert_equal "Contratar fornecedor", journey["events"].find { it["type"] == "card" }["card"]["title"]
    assert_equal 0, journey["hiddenCount"]
  end
end
