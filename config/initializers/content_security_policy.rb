# Be sure to restart your server when you modify this file.

# Política de segurança de conteúdo (CSP), aplicada de fato (não só relatório).
# https://guides.rubyonrails.org/security.html#content-security-policy-header

Rails.application.configure do
  config.content_security_policy do |policy|
    # Em dev o Vite serve os arquivos direto da porta dele (skipProxy) e manda o HMR por ws.
    vite = ("http://#{ViteRuby.config.host_with_port}" if Rails.env.development?)
    vite_ws = ("ws://#{ViteRuby.config.host_with_port}" if Rails.env.development?)

    policy.default_src :self
    policy.base_uri :self
    policy.object_src :none
    policy.frame_ancestors :none
    policy.form_action :self
    policy.manifest_src :self
    policy.worker_src :self
    policy.img_src(*[ :self, :data, vite ].compact)
    policy.font_src(*[ :self, :data, vite ].compact)
    # Scripts só do próprio site ou com o nonce da requisição (tema, preâmbulo do React Refresh).
    # Cloudflare Turnstile (login, cadastro, esqueci a senha): script e iframe do desafio.
    turnstile = "https://challenges.cloudflare.com"
    policy.script_src(*[ :self, turnstile, vite ].compact)
    policy.frame_src turnstile
    # Estilo inline liberado de propósito: sonner, react-remove-scroll (Radix) e o Vite
    # em dev injetam <style> sem nonce, e o Radix posiciona menus por style. O risco de
    # CSS injetado é bem menor que o de script, que segue estrito.
    policy.style_src(*[ :self, :unsafe_inline, vite ].compact)
    # Action Cable (Solid Cable) no mesmo host: 'self' não cobre ws/wss em todo navegador.
    # O contexto é o controller ou, sem controller (404 de rota), o próprio request.
    cable = -> { req = is_a?(ActionDispatch::Request) ? self : request; "#{req.ssl? ? "wss" : "ws"}://#{req.host_with_port}" }
    policy.connect_src(*[ :self, cable, vite, vite_ws ].compact)
  end

  # Nonce novo por requisição. Só no script-src: nonce no style-src anularia o 'unsafe-inline'.
  config.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[script-src]
end
