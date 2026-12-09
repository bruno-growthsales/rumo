# Cadastro aberto pela tela de login. Em produção a instalação pode fechar
# (ALLOW_SIGNUP=false): as contas entram por convite ou pelo admin.
module Signup
  def self.open? = ENV.fetch("ALLOW_SIGNUP", "true") != "false"
end
