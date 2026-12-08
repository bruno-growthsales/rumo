require "test_helper"

class ActivityLogTest < ActiveSupport::TestCase
  setup do
    as users(:one)
    @project = build_project
    @card = @project.cards.create!(title: "Pedidos se perdem", area: @project.areas.first)
  end

  test "cada registro encadeia o hash do anterior" do
    3.times { |i| @card.update!(impact: "Impacto #{i}") }
    logs = @project.activity_logs.to_a
    assert_equal (1..logs.size).to_a, logs.map(&:seq)
    assert @project.activity_intact?
  end

  test "alterar um registro direto no banco quebra a sequência" do
    @card.update!(impact: "Original")
    ActivityLog.where(project: @project).order(:seq).last.then { |l| ActivityLog.where(id: l.id).update_all(to_value: "Adulterado") }
    assert_not @project.reload.activity_intact?
  end

  test "registro salvo é somente leitura" do
    log = @project.activity_logs.first
    assert log.readonly?
    assert_raises(ActiveRecord::ReadOnlyRecord) { log.update!(what: "outra coisa") }
    assert_raises(ActiveRecord::ReadOnlyRecord) { log.destroy }
  end

  test "sequência é por projeto" do
    other = build_project
    other.cards.create!(title: "Outro", area: other.areas.first)
    assert_equal 1, other.activity_logs.first.seq
  end
end
