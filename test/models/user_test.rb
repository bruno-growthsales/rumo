require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "iniciais automáticas vêm do nome" do
    user = User.new(name: "Ana Paula de Souza")
    assert_equal "AP", user.initials
    assert_equal "BR", User.new(name: "Bruno").initials
  end

  test "iniciais personalizadas valem no lugar das automáticas" do
    user = users(:one)
    user.update!(avatar_initials: " a b c ")
    assert_equal "ABC", user.avatar_initials
    assert_equal "ABC", user.initials
    assert_equal user.auto_initials, User.new(name: user.name).initials
  end

  test "iniciais em branco voltam para as automáticas" do
    user = users(:one)
    user.update!(avatar_initials: "XY")
    user.update!(avatar_initials: "  ")
    assert_nil user.avatar_initials
    assert_equal user.auto_initials, user.initials
  end

  test "iniciais têm até 3 caracteres" do
    user = users(:one)
    assert_not user.update(avatar_initials: "ABCD")
    assert user.errors.of_kind?(:avatar_initials, :too_long)
  end
end
