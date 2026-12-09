require "test_helper"

class NotificationsMailerTest < ActionMailer::TestCase
  setup { @project = build_project(admin: users(:one)) }

  test "convite para quem já tem conta vai no idioma de quem recebe, com projeto, quem convidou e onde aceitar" do
    users(:two).update!(locale: "en")
    mail = NotificationsMailer.invited(users(:two), @project, users(:one))

    assert_equal [ "two@example.com" ], mail.to
    assert_equal "Invitation to #{@project.name} on Rumo", mail.subject
    assert_match "Ana Souza (one@example.com) invited you", mail.text_part.body.to_s
    assert_match "accept or decline", mail.text_part.body.to_s
    assert_match "http://example.com/", mail.text_part.body.to_s
    assert_match "<strong>#{@project.name}</strong>", mail.html_part.body.to_s
  end

  test "sem idioma escolhido, vai em pt-BR" do
    users(:two).update!(locale: nil)
    mail = NotificationsMailer.invited(users(:two), @project, users(:one))
    assert_equal "Convite para #{@project.name} no Rumo", mail.subject
    assert_match "aceitar ou recusar", mail.text_part.body.to_s
  end
end
