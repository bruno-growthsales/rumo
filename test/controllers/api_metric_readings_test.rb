require "test_helper"

# Leitura de métrica por integração (webhook, planilha): token pessoal, permissões da pessoa.
class ApiMetricReadingsTest < ActionDispatch::IntegrationTest
  setup do
    build_project(admin: users(:one), colaborador: users(:two))
    users(:one).update!(strategist: true)
    @metric = Objective.create!(title: "Clientes").metrics.create!(name: "Clientes pagantes", target_value: 1000)
    _, @token = ApiToken.issue!(users(:one), "Planilha")
    Current.reset
  end

  def post_reading(body, token: @token, metric: @metric)
    post "/api/metrics/#{metric.id}/readings", params: body.to_json, headers: { "Authorization" => "Bearer #{token}", "Content-Type" => "application/json" }
    response.parsed_body
  end

  test "registra a leitura com origem api" do
    data = post_reading({ value: 410, date: "2026-12-01" })
    assert_response :created
    assert_equal 410.0, data["metric"]["current_value"]
    reading = @metric.readings.sole
    assert_equal [ "api", Date.new(2026, 12, 1), "Ana Souza" ], [ reading.via, reading.read_on, reading.author_name ]
    assert_equal "api", StrategyLog.find_by(what: "reading.recorded").via
  end

  test "sem token não entra" do
    post_reading({ value: 1 }, token: "rumo_errado")
    assert_response :unauthorized
    assert_empty @metric.readings
  end

  test "token de quem não pode lançar é recusado" do
    _, other = ApiToken.issue!(users(:two), "Outro")
    post_reading({ value: 1 }, token: other)
    assert_response :forbidden
  end

  test "métrica inexistente, valor faltando e data inválida" do
    post "/api/metrics/0/readings", params: { value: 1 }.to_json, headers: { "Authorization" => "Bearer #{@token}", "Content-Type" => "application/json" }
    assert_response :not_found
    post_reading({ date: "2026-12-01" })
    assert_response :unprocessable_content
    post_reading({ value: 1, date: "ontem" })
    assert_response :unprocessable_content
    post_reading({ value: 1, date: (Date.current + 2).iso8601 })
    assert_response :unprocessable_content
  end
end
