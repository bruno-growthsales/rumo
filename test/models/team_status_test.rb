require "test_helper"

class TeamStatusTest < ActiveSupport::TestCase
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    as users(:one)
    @card = planned_card(@project)
    @card.move_to!(2)
  end

  test "por pessoa: em andamento, atrasado, parado, saúde e carga" do
    StatusUpdate.post!(card: @card, user: users(:one), health: "at_risk", note: "Falta acesso")
    @project.cards.create!(title: "Outro aberto", area: @project.areas.first, owner: users(:one))
    travel 6.days
    rows = TeamStatus.new([ @project ]).people.index_by { it[:user][:name] }
    ana = rows["Ana Souza"]
    # O card, a subtarefa que veio da ideia (responsável: Ana) e o outro aberto.
    assert_equal 3, ana[:load]
    assert_equal [ @card.id ], ana[:doing].map { it[:id] }
    # O card (prazo vem da subtarefa) e a própria subtarefa, ambos da Ana.
    assert_equal [ @card.id, @card.children.sole.id ], ana[:late].map { it[:id] }
    assert_equal [ @card.id ], ana[:stale].map { it[:id] }
    assert_equal "at_risk", ana[:health][:health]
    assert_equal 0, rows["Caio Lima"][:load]
  end

  test "parado só depois dos dias do projeto e filtro por área" do
    @project.update!(status_stale_days: 10)
    travel 6.days
    ana = TeamStatus.new([ @project ]).people(user_id: users(:one).id).first
    assert_empty ana[:stale]
    other_area = @project.areas.second
    assert_empty TeamStatus.new([ @project ], area_id: other_area.id).people(user_id: users(:one).id).first[:doing]
  end

  test "resumo da pessoa: feito, em andamento e em risco" do
    @card.children.first.check!(true)
    StatusUpdate.post!(card: @card, user: users(:one), health: "off_track", note: "Sem verba")
    other = @project.cards.create!(title: "Integração", area: @project.areas.first, owner: users(:one))
    other.update_columns(stage: Card.stages[:executing])
    summary = TeamStatus.new([ @project ]).summary(users(:one), period: "yesterday")
    assert_equal [ [ "stage", "Canal único", 4 ] ], summary[:done].map { [ it[:what], it[:title], it[:stage] ] }
    assert_equal [ "off_track" ], summary[:status_updates].map { it[:health] }
    assert_equal [ @card.id, other.id ].sort, summary[:doing].map { it[:id] }.sort
    assert_equal [ @card.id ], summary[:at_risk].map { it[:id] }
    assert_equal [ "off_track" ], summary[:at_risk].first[:reasons]
    assert_raises(ArgumentError) { TeamStatus.new([ @project ]).summary(users(:one), period: "mês") }
  end
end
