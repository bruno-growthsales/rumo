require "test_helper"

# Em teste o envio é :test. Aqui ele vira :smtp (só montando a mensagem, sem
# enviar) para conferir de onde vêm servidor e remetente.
class SmtpDeliveryTest < ActionMailer::TestCase
  ENV_SMTP = { address: "env.example.com", port: 2525, user_name: "env-user", password: "env-pass", authentication: :plain, enable_starttls_auto: true }.freeze

  setup do
    @method, @settings = ActionMailer::Base.delivery_method, ActionMailer::Base.smtp_settings
    ActionMailer::Base.delivery_method = :smtp
    ActionMailer::Base.smtp_settings = ENV_SMTP.dup
    @mail_from = ENV["MAIL_FROM"]
  end

  teardown do
    ActionMailer::Base.delivery_method, ActionMailer::Base.smtp_settings = @method, @settings
    ENV["MAIL_FROM"] = @mail_from
  end

  test "SMTP salvo na interface vale mais que o das variáveis, em todos os mailers" do
    SmtpSetting.instance.update!(address: "db.example.com", port: 465, username: "db-user", password: "db-pass", authentication: "login", from_address: "Equipe <equipe@example.com>")

    [ PasswordsMailer.reset(users(:one)), SystemMailer.smtp_test(users(:one)) ].each do |delivery|
      mail = delivery.message
      settings = mail.delivery_method.settings
      assert_kind_of Mail::SMTP, mail.delivery_method
      assert_equal [ "db.example.com", 465, "db-user", "db-pass", :login, true ], settings.values_at(:address, :port, :user_name, :password, :authentication, :tls)
      assert_equal [ "equipe@example.com" ], mail.from
    end
  end

  test "sem SMTP salvo, usa o das variáveis e MAIL_FROM" do
    ENV["MAIL_FROM"] = "Rumo <env@example.com>"
    mail = PasswordsMailer.reset(users(:one)).message
    assert_equal [ "env.example.com", 2525, "env-user", "env-pass" ], mail.delivery_method.settings.values_at(:address, :port, :user_name, :password)
    assert_equal [ "env@example.com" ], mail.from
  end

  test "salvar vale no próximo envio, sem reiniciar" do
    assert_equal "env.example.com", PasswordsMailer.reset(users(:one)).message.delivery_method.settings[:address]
    SmtpSetting.instance.update!(address: "novo.example.com")
    assert_equal "novo.example.com", PasswordsMailer.reset(users(:one)).message.delivery_method.settings[:address]
  end

  test "com envio :test nada muda" do
    ActionMailer::Base.delivery_method = :test
    SmtpSetting.instance.update!(address: "db.example.com")
    assert_kind_of Mail::TestMailer, PasswordsMailer.reset(users(:one)).message.delivery_method
  end
end
