require "test_helper"

# O healthcheck do deploy bate em 127.0.0.1/up: fora do desenvolvimento não pode
# cair no redirecionamento para localhost.
class HealthCheckTest < ActionDispatch::IntegrationTest
  test "127.0.0.1/up responde direto, sem redirecionar" do
    host! "127.0.0.1"
    get "/up"
    assert_response :success
  end

  test "o redirecionamento de 127.0.0.1 para localhost só existe em desenvolvimento" do
    assert_not Rails.env.development?
    assert_raises(ActionController::RoutingError) { Rails.application.routes.recognize_path("http://127.0.0.1/qualquer") }
  end
end
