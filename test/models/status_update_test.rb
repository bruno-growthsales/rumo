require "test_helper"

class StatusUpdateTest < ActiveSupport::TestCase
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    as users(:one)
    @card = planned_card(@project)
    @card.move_to!(2)
  end

  test "posta status, entra no histórico com chave neutra e mantém a cadeia" do
    update = StatusUpdate.post!(card: @card, user: users(:one), health: "at_risk", note: "  Fornecedor atrasou  ")
    assert_equal "Fornecedor atrasou", update.note
    assert_equal "Ana Souza", update.author_name
    log = @project.activity_logs.reorder(:seq).last
    assert_equal [ "nota", "status.at_risk", "Fornecedor atrasou" ], [ log.kind, log.what, log.to_value ]
    assert @project.activity_intact?
  end

  test "só aceita as saúdes conhecidas e nota curta" do
    assert_raises(ActiveRecord::RecordInvalid) { StatusUpdate.post!(card: @card, user: users(:one), health: "verde") }
    assert_raises(ActiveRecord::RecordInvalid) { StatusUpdate.post!(card: @card, user: users(:one), health: "on_track", note: "x" * 281) }
    assert_equal 0, StatusUpdate.count
  end

  test "só acrescenta: não edita nem apaga" do
    update = StatusUpdate.post!(card: @card, user: users(:one), health: "on_track")
    assert_raises(ActiveRecord::ReadOnlyRecord) { update.update!(health: "off_track") }
    assert_raises(ActiveRecord::ReadOnlyRecord) { update.destroy }
  end

  test "a mais recente de cada card e o pedido em aberto respondido" do
    request = StatusRequest.create!(card: @card, user: users(:one))
    travel 1.minute
    StatusUpdate.post!(card: @card, user: users(:one), health: "on_track")
    travel 1.minute
    StatusUpdate.post!(card: @card, user: users(:two), health: "off_track", note: "Parou")
    assert_equal "off_track", StatusUpdate.latest_by_card([ @card.id ])[@card.id].health
    assert request.reload.answered_at
  end

  test "sai junto quando o card é apagado" do
    StatusUpdate.post!(card: @card, user: users(:one), health: "on_track")
    StatusRequest.create!(card: @card, user: users(:one))
    @card.destroy!
    assert_equal 0, StatusUpdate.count
    assert_equal 0, StatusRequest.count
  end
end
