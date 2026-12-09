require "test_helper"

class AvatarsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as @user
  end

  test "envia, mostra e remove a foto" do
    patch profile_avatar_path, params: { avatar: fixture_file_upload("avatar.png", "image/png") }
    @user.reload
    assert @user.avatar_version
    assert_equal "/avatars/#{@user.id}?v=#{@user.avatar_version}", @user.avatar_url

    get @user.avatar_url
    assert_response :success
    assert_equal "image/png", response.media_type

    delete profile_avatar_path
    assert_nil @user.reload.avatar_version
    assert_not Avatar.exists?(user_id: @user.id)
  end

  test "recusa arquivo que não é imagem, mesmo dizendo que é" do
    file = Rack::Test::UploadedFile.new(StringIO.new("<script>alert(1)</script>"), "image/png", original_filename: "x.png")
    patch profile_avatar_path, params: { avatar: file }
    assert_nil @user.reload.avatar_version
    assert_equal I18n.t("flash.avatar_invalid", locale: @user.locale.presence || :"pt-BR"), flash[:alert]
  end

  test "foto de quem não divide projeto não aparece" do
    other = User.create!(name: "Fora", email_address: "fora@example.com", password: "password-123")
    other.replace_avatar!(fixture_file_upload("avatar.png", "image/png"))
    get other.avatar_url
    assert_response :not_found
  end
end
