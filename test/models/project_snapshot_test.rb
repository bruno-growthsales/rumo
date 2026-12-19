require "test_helper"

class ProjectSnapshotTest < ActiveSupport::TestCase
  setup do
    @project = build_project(admin: users(:one))
    as users(:one)
    @card = planned_card(@project)
    @sol = @card.solutions.first
  end

  def payload = ProjectSnapshot.new(@project, users(:one)).to_h[:cards].index_by { it[:id] }

  test "subtarefa de ideia leva a ideia de origem e a nota; a ideia usada fica marcada" do
    sub = @card.children.first
    cards = payload
    assert_equal [ @sol.id, { ice: [ 9, 8, 7 ], reach: nil, effort: nil, urgency: nil, riskReduction: nil, moscow: nil } ], cards[sub.id].values_at(:solutionId, :idea)
    assert_equal [ true, sub.id ], cards[@card.id][:solutions].sole.values_at(:inUse, :subtaskId)
    assert_equal (Date.current + 5).iso8601, cards[@card.id][:dueOn], "prazo do card vem da subtarefa aberta"
    assert_not cards[@card.id].key?(:steps)
  end

  test "uma consulta só ao histórico para o projeto inteiro" do
    3.times { |i| @card.solutions.create!(title: "Extra #{i}", impact: 5, confidence: 5, ease: 5) }
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] if payload[:sql].include?("activity_logs") }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { ProjectSnapshot.new(@project, users(:one)).to_h }
    # Última atividade dos cards: uma consulta, não uma por card ou ideia.
    assert_equal 1, queries.size
  end
end
