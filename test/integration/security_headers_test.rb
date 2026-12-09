require "test_helper"

class SecurityHeadersTest < ActionDispatch::IntegrationTest
  test "página responde com CSP estrita e o nonce dos scripts inline" do
    get new_session_path
    assert_response :success

    csp = response.headers["Content-Security-Policy"]
    assert csp, "sem Content-Security-Policy"
    [ "default-src 'self'", "object-src 'none'", "base-uri 'self'", "frame-ancestors 'none'",
      "form-action 'self'", "img-src 'self' data:", "font-src 'self' data:", "style-src 'self' 'unsafe-inline'" ].each do |directive|
      assert_includes csp, directive
    end
    assert_match %r{connect-src 'self' ws://www\.example\.com(;|$)}, csp
    assert_no_match(/unsafe-eval/, csp)

    # Além do próprio site, só o Turnstile da Cloudflare (script e iframe do desafio).
    nonce = csp[%r{script-src 'self' https://challenges\.cloudflare\.com 'nonce-([^']+)'(;|$)}, 1]
    assert_includes csp, "frame-src https://challenges.cloudflare.com;"
    assert nonce, "script-src sem nonce: #{csp}"
    # Tema inline e página inicial do Inertia levam o mesmo nonce.
    assert_includes response.body, %(<script nonce="#{nonce}">)
    assert_match(/<script[^>]*data-page[^>]*nonce="#{Regexp.escape(nonce)}"/, response.body)
  end

  test "nonce muda a cada requisição" do
    get new_session_path
    first = response.headers["Content-Security-Policy"][/'nonce-([^']+)'/, 1]
    get new_session_path
    assert_not_equal first, response.headers["Content-Security-Policy"][/'nonce-([^']+)'/, 1]
  end

  test "cabeçalhos de privacidade e permissões" do
    get new_session_path
    assert_equal "strict-origin-when-cross-origin", response.headers["Referrer-Policy"]
    %w[camera=() microphone=() geolocation=()].each { |feature| assert_includes response.headers["Permissions-Policy"], feature }
  end

  test "política monta sem controller no contexto (só o request) e usa wss em https" do
    request = ActionDispatch::Request.new(Rack::MockRequest.env_for("https://rumo.test/"))
    csp = Rails.application.config.content_security_policy.build(request, nil, [])
    assert_match %r{connect-src 'self' wss://rumo\.test(;|$)}, csp
  end
end
