require "test_helper"

class StatusRequestJobTest < ActiveJob::TestCase
  setup do
    @project = build_project(admin: users(:one), colaborador: users(:two))
    as users(:one)
    @card = planned_card(@project)
    @card.move_to!(2)
  end

  test "pede atualização ao responsável do card parado, sem duplicar" do
    travel 2.days
    assert_no_difference(-> { StatusRequest.count }) { StatusRequestJob.perform_now }
    travel 2.days
    assert_difference(-> { StatusRequest.open.count }, 1) { StatusRequestJob.perform_now }
    assert_no_difference(-> { StatusRequest.count }) { StatusRequestJob.perform_now }
    request = StatusRequest.last
    assert_equal [ @card, users(:one) ], [ request.card, request.user ]

    notice = Notifications.new(users(:one), [ @project ]).all.find { it[:kind] == "status" }
    assert_equal [ "s#{request.id}", "need" ], [ notice[:key], notice[:group] ]
  end

  test "status postado responde o pedido; outro só depois de novo prazo" do
    travel 4.days
    StatusRequestJob.perform_now
    StatusUpdate.post!(card: @card, user: users(:one), health: "on_track")
    assert_equal 0, StatusRequest.open.count
    assert_nil Notifications.new(users(:one), [ @project ]).all.find { it[:kind] == "status" }
    travel 1.day
    assert_no_difference(-> { StatusRequest.count }) { StatusRequestJob.perform_now }
  end

  test "respeita a preferência de aviso" do
    users(:one).notification_preferences.create!(kind: "status", bell: false, mail: false)
    travel 4.days
    assert_no_difference(-> { StatusRequest.count }) { StatusRequestJob.perform_now }
  end

  test "card que saiu de Executando fecha o pedido" do
    travel 4.days
    StatusRequestJob.perform_now
    @card.move_to!(1)
    StatusRequestJob.perform_now
    assert_equal 0, StatusRequest.open.count
  end
end
