require "test_helper"

class NotificationsTest < ActiveSupport::TestCase
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    as users(:one)
    @card = planned_card(@project)
    @card.move_to!(2)
  end

  test "pendências vão para precisa de você e o resto para novidades" do
    # Predecessora aberta (fim-fim) trava o card em Executando.
    @project.cards.create!(title: "Contrato", area: @project.areas.first).link_to!(@card, kind: "blocks", dependency: "ff")
    @card.comments.create!(user: users(:two), body: "@Ana Souza dá uma olhada")
    groups = Notifications.new(users(:one), [ @project ]).all.to_h { [ _1[:kind], _1[:group] ] }
    assert_equal "need", groups["trava"]
    assert_equal "news", groups["mencao"]
  end

  test "consultas não crescem com o número de projetos" do
    counts = [ 1, 3 ].map do |n|
      projects = [ @project ] + Array.new(n) { busy_project }
      queries { Notifications.new(User.find(users(:one).id), projects).all }
    end
    assert_equal counts.first, counts.last
  end

  test "sem projetos não consulta nada além das leituras" do
    assert_equal [], Notifications.new(users(:one), []).all
  end

  private
    def busy_project
      project = build_project(admin: users(:one), colaborador: users(:two))
      card = planned_card(project)
      card.move_to!(2)
      card.add_subtask!(title: "Parte", owner_id: users(:one).id, due_date: Date.current)
      card.comments.create!(user: users(:two), body: "@Ana Souza veja")
      project
    end

    def queries
      count = 0
      sub = ActiveSupport::Notifications.subscribe("sql.active_record") { |*, payload| count += 1 unless payload[:name] == "SCHEMA" || payload[:cached] }
      yield
      count
    ensure
      ActiveSupport::Notifications.unsubscribe(sub)
    end
end
