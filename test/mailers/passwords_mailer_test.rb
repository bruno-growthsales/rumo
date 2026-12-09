require "test_helper"

class PasswordsMailerTest < ActionMailer::TestCase
  setup { @project = build_project(admin: users(:one)) }

  test "convite com conta nova diz quem convidou e pede para criar a senha e aceitar, no idioma de quem recebe" do
    users(:two).update!(locale: "es")
    mail = PasswordsMailer.invite(users(:two), @project, users(:one))

    assert_equal [ "two@example.com" ], mail.to
    assert_equal "Te invitaron a #{@project.name} en Rumo", mail.subject
    assert_match "Ana Souza te invitó al proyecto #{@project.name}", mail.text_part.body.to_s
    assert_match "acepta la invitación", mail.text_part.body.to_s
    assert_match "/passwords/", mail.text_part.body.to_s
  end

  test "em pt-BR por padrão" do
    mail = PasswordsMailer.invite(users(:two), @project, users(:one))
    assert_equal "Você foi convidado para #{@project.name} no Rumo", mail.subject
    assert_match "Ana Souza convidou você", mail.html_part.body.to_s
  end

  test "link do convite ainda vale depois de 15 minutos e para de valer quando a senha é definida" do
    mail = PasswordsMailer.invite(users(:two), @project, users(:one))
    token = mail.text_part.body.to_s[%r{/passwords/([^/\s]+)/edit}, 1]

    travel 3.days do
      assert_equal users(:two), User.find_by_token_for(:invitation, token)
      users(:two).update!(password: "nova-senha-123")
      assert_nil User.find_by_token_for(:invitation, token)
    end
    travel(8.days) { assert_nil User.find_by_token_for(:invitation, token) }
  end
end
