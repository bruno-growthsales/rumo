require "test_helper"

class NotificationsMailerTest < ActionMailer::TestCase
  setup { @project = build_project(admin: users(:one)) }

  test "aviso de adicionado vai no idioma de quem recebe, com projeto e quem adicionou" do
    users(:two).update!(locale: "en")
    mail = NotificationsMailer.added(users(:two), @project, users(:one))

    assert_equal [ "two@example.com" ], mail.to
    assert_equal "You were added to #{@project.name} on Rumo", mail.subject
    assert_match "Ana Souza (one@example.com) added you", mail.text_part.body.to_s
    assert_match "<strong>#{@project.name}</strong>", mail.html_part.body.to_s
  end

  test "sem idioma escolhido, vai em pt-BR" do
    users(:two).update!(locale: nil)
    mail = NotificationsMailer.added(users(:two), @project, users(:one))
    assert_equal "Você foi adicionado a #{@project.name} no Rumo", mail.subject
  end
end
