require "test_helper"

class ProjectSnapshotTest < ActiveSupport::TestCase
  setup do
    @project = build_project(admin: users(:one))
    as users(:one)
    @card = planned_card(@project)
    @sol = @card.solutions.first
  end

  def solution_payload(id)
    ProjectSnapshot.new(@project, users(:one)).to_h[:cards].flat_map { |c| c[:solutions] }.find { |s| s[:id] == id }
  end

  test "conta só as remarcações de prazo que tinham valor anterior" do
    other = @card.solutions.create!(title: "Planilha", impact: 5, confidence: 5, ease: 5)
    @card.log!(kind: "acao", what: "solution.due_on", from: "", to: "2026-12-10", solution: other)
    @card.log!(kind: "acao", what: "solution.due_on", from: "2026-12-10", to: "2026-12-15", solution: @sol)
    @card.log!(kind: "acao", what: "solution.due_on", from: "2026-12-15", to: "2026-12-20", solution: @sol)
    @card.log!(kind: "acao", what: "solution.starts_on", from: "2026-12-01", to: "2026-12-02", solution: @sol)

    assert_equal 2, solution_payload(@sol.id)[:dueMoved]
    assert_equal 0, solution_payload(other.id)[:dueMoved]
  end

  test "uma consulta só ao histórico para o projeto inteiro" do
    3.times { |i| @card.solutions.create!(title: "Extra #{i}", impact: 5, confidence: 5, ease: 5) }
    queries = []
    callback = ->(*, payload) { queries << payload[:sql] if payload[:sql].include?("activity_logs") }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { ProjectSnapshot.new(@project, users(:one)).to_h }
    # Remarcações de prazo e última atividade dos cards: uma consulta cada, não uma por solução.
    assert_equal 2, queries.size
  end
end
