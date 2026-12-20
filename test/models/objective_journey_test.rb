require "test_helper"

# Jornada do objetivo: histórico das metas, leituras e marcos dos cards ligados, com a
# visibilidade de quem lê (card de projeto alheio só como contagem, sem título).
class ObjectiveJourneyTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @mine = build_project(admin: users(:one))
    @alien = build_project(admin: users(:two), lock_mode: "free")
    as users(:one)
    @objective = Objective.create!(title: "1.000 clientes pagantes")
    @metric = @objective.metrics.create!(name: "Clientes pagantes", start_value: 320, target_value: 1000, unit: "clientes")
    @card = planned_card(@mine)
    @card.move_to!(2)
    StatusUpdate.post!(card: @card, user: users(:one), health: "at_risk", note: "Esperando acesso")
    CardMetric.create!(card: @card, metric: @metric)
    @metric.record!(value: 410, on: Date.current - 1)

    as users(:two)
    @secret = @alien.cards.create!(title: "Projeto secreto", area: @alien.areas.first)
    @secret.move_to!(2)
    StatusUpdate.post!(card: @secret, user: users(:two), health: "off_track", note: "Nota secreta")
    CardMetric.create!(card: @secret, metric: @metric)
    # Proposta da IA: só quem edita as metas vê, nem como contagem.
    CardMetric.create!(card: @mine.cards.create!(title: "Ideia proposta", area: @mine.areas.first), metric: @metric, proposed: true)
    Current.reset
  end

  def journey(user) = ObjectiveJourney.new(@objective, user).to_h

  test "histórico e status de card ligado avisam as telas das metas; card solto, só o projeto" do
    strategy = InertiaRails::LiveStream.names(Strategy::STREAM)
    as users(:one)
    assert_enqueued_with(job: InertiaRails::LiveBroadcastJob, args: [ strategy, nil ]) { @card.update!(title: "Lembrete com pauta") }
    assert_enqueued_with(job: InertiaRails::LiveBroadcastJob, args: [ strategy, nil ]) { StatusUpdate.post!(card: @card, user: users(:one), health: "on_track") }
    loose = @mine.cards.create!(title: "Solto", area: @mine.areas.first)
    clear_enqueued_jobs
    loose.update!(title: "Solto de vez")
    assert enqueued_jobs.any?
    assert enqueued_jobs.none? { it["arguments"].first == strategy }
  end

  test "junta histórico, leituras e marcos dos cards que a pessoa acessa" do
    data = journey(users(:one))
    events = data[:events]
    reading = events.find { it[:type] == "reading" }
    assert_equal [ 410.0, "clientes", (Date.current - 1).iso8601 ], [ reading[:value], reading[:metric][:unit], reading[:on] ]
    assert_empty events.select { it[:what] == "reading.recorded" }, "leitura não se repete no histórico"
    assert events.any? { it[:type] == "log" && it[:what] == "objective.created" }

    mine = events.select { it[:type] == "card" }
    assert_equal %w[created executing status], mine.map { it[:milestone] }.sort
    assert mine.all? { it[:card][:title] == "Pedidos se perdem" }
    status = mine.find { it[:milestone] == "status" }
    assert_equal [ "at_risk", "Esperando acesso" ], status.values_at(:health, :note)
    assert_equal [ "Clientes pagantes" ], status[:metrics]
  end

  test "card de projeto alheio entra só como contagem, sem título nem nota" do
    data = journey(users(:one))
    json = data.to_json
    assert_not_includes json, "Projeto secreto"
    assert_not_includes json, "Nota secreta"
    assert_not_includes json, "Ideia proposta"
    assert_equal 3, data[:hidden_count]
    assert_equal %w[created executing status], data[:hidden].map { it[:milestone] }.sort
    assert data[:hidden].all? { it.keys.sort == %i[count milestone on] }

    # Do outro lado: quem só está no projeto alheio não vê o card do primeiro.
    other = journey(users(:two))
    assert other[:events].any? { it[:type] == "card" && it[:card][:title] == "Projeto secreto" }
    assert_not_includes other.to_json, "Pedidos se perdem"
    assert_equal 3, other[:hidden_count]
  end

  test "quem edita as metas vê a ligação proposta" do
    users(:one).update!(strategist: true)
    data = journey(users(:one))
    assert data[:events].any? { it[:type] == "card" && it[:card][:title] == "Ideia proposta" && it[:milestone] == "created" }
  end
end
