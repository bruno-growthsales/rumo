require "test_helper"

class ProfilesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as @user
  end

  test "nome, cargo, cor e idioma mudam sem a senha atual" do
    patch profile_path, params: { name: "Ana Paula", job: "Gerente", color: "verde", locale: "es", email_address: @user.email_address }
    @user.reload
    assert_equal [ "Ana Paula", "Gerente", "verde", "es" ], [ @user.name, @user.job, @user.color, @user.locale ]
  end

  test "e-mail igual com outra caixa não pede a senha atual" do
    patch profile_path, params: { name: "Ana", email_address: " ONE@example.com " }
    assert_equal "Ana", @user.reload.name
  end

  test "trocar o e-mail pede a senha atual" do
    patch profile_path, params: { email_address: "ana@novo.com" }
    assert_equal "one@example.com", @user.reload.email_address
    assert_equal "Senha atual não confere", inertia_error(:password_challenge)

    patch profile_path, params: { email_address: "ana@novo.com", password_challenge: "errada" }
    assert_equal "one@example.com", @user.reload.email_address

    patch profile_path, params: { email_address: "ana@novo.com", password_challenge: "password" }
    assert_equal "ana@novo.com", @user.reload.email_address
  end

  test "trocar a senha pede a senha atual e derruba as outras sessões" do
    other = @user.sessions.create!
    current = Current.session

    patch profile_path, params: { password: "nova-senha-123" }
    assert @user.reload.authenticate("password")
    assert Session.exists?(other.id)

    patch profile_path, params: { password: "nova-senha-123", password_challenge: "password" }
    assert @user.reload.authenticate("nova-senha-123")
    assert_not Session.exists?(other.id)
    assert Session.exists?(current.id)
  end

  test "senha nova precisa bater com a confirmação" do
    patch profile_path, params: { password: "nova-senha-123", password_confirmation: "outra-senha-123", password_challenge: "password" }
    assert @user.reload.authenticate("password")
    assert inertia_error(:password_confirmation).present?

    patch profile_path, params: { password: "nova-senha-123", password_confirmation: "nova-senha-123", password_challenge: "password" }
    assert @user.reload.authenticate("nova-senha-123")
  end

  test "mudança sem senha nova não derruba sessões" do
    other = @user.sessions.create!
    patch profile_path, params: { name: "Ana" }
    assert Session.exists?(other.id)
  end

  test "erro da senha atual vem no idioma da pessoa" do
    @user.update!(locale: "en")
    patch profile_path, params: { email_address: "ana@novo.com", password_challenge: "errada" }
    assert_equal "Current password is incorrect", inertia_error(:password_challenge)
  end

  test "iniciais do avatar: até 3 caracteres, vazio volta às automáticas" do
    patch profile_path, params: { avatar_initials: "bz" }
    assert_equal "BZ", @user.reload.initials

    patch profile_path, params: { avatar_initials: "ABCD" }
    assert_equal "BZ", @user.reload.avatar_initials
    assert inertia_error(:avatar_initials)

    patch profile_path, params: { avatar_initials: "" }
    assert_nil @user.reload.avatar_initials
    assert_equal @user.auto_initials, @user.initials
  end

  private
    def inertia_error(key) = session[:inertia_errors]&.with_indifferent_access&.dig(key)
end
