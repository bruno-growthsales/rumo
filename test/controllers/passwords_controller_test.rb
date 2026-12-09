require "test_helper"

class PasswordsControllerTest < ActionDispatch::IntegrationTest
  setup { @user = User.take }

  test "new" do
    get new_password_path
    assert_response :success
  end

  test "create envia o e-mail" do
    post passwords_path, params: { email_address: @user.email_address }
    assert_enqueued_email_with PasswordsMailer, :reset, args: [ @user ]
    assert_redirected_to new_session_path
  end

  test "create para e-mail desconhecido não envia nada" do
    post passwords_path, params: { email_address: "missing-user@example.com" }
    assert_enqueued_emails 0
    assert_redirected_to new_session_path
  end

  test "link do convite abre e define a senha mesmo dias depois" do
    token = @user.generate_token_for(:invitation)
    travel 2.days do
      get edit_password_path(token)
      assert_response :success
      put password_path(token), params: { password: "senha-do-convite", password_confirmation: "senha-do-convite" }
      assert_redirected_to new_session_path
      assert @user.reload.authenticate("senha-do-convite")
    end
  end

  test "edit com token inválido volta" do
    get edit_password_path("invalid token")
    assert_redirected_to new_password_path
  end

  test "update troca a senha" do
    assert_changes -> { @user.reload.password_digest } do
      put password_path(@user.password_reset_token), params: { password: "nova-senha-123", password_confirmation: "nova-senha-123" }
      assert_redirected_to new_session_path
    end
  end

  test "update com senhas diferentes não troca" do
    token = @user.password_reset_token
    assert_no_changes -> { @user.reload.password_digest } do
      put password_path(token), params: { password: "nova-senha-123", password_confirmation: "outra-senha-123" }
      assert_redirected_to edit_password_path(token)
    end
  end
end
