require "test_helper"

class SmtpSettingTest < ActiveSupport::TestCase
  def valid_attrs = { address: "smtp.example.com", port: 587, username: "rumo", password: "segredo-123", from_address: "Rumo <no-reply@example.com>" }

  test "senha fica criptografada no banco e volta legível pelo modelo" do
    SmtpSetting.instance.update!(valid_attrs)
    raw = SmtpSetting.connection.select_value("SELECT password FROM smtp_settings WHERE id = 1")
    assert_not_includes raw, "segredo-123"
    assert_equal "segredo-123", SmtpSetting.current.password
  end

  test "valida servidor, porta, autenticação e remetente" do
    s = SmtpSetting.instance
    s.assign_attributes(address: " ", port: 0, authentication: "xoauth", from_address: "sem arroba")
    assert_not s.valid?
    assert_equal %i[address authentication from_address port].sort, s.errors.attribute_names.sort
    s.assign_attributes(valid_attrs.merge(port: 65_536, authentication: "login"))
    assert_not s.valid?
    s.port = 465
    assert s.valid?
    s.from_address = "no-reply@example.com"
    assert s.valid?
  end

  test "uma linha só" do
    assert_nil SmtpSetting.current
    SmtpSetting.instance.update!(valid_attrs)
    assert_equal SmtpSetting.current, SmtpSetting.instance
    assert_raises(ActiveRecord::StatementInvalid) { SmtpSetting.create!(valid_attrs.merge(id: 2)) }
    assert_equal 1, SmtpSetting.count
  end

  test "senha em branco mantém a salva; remove_password apaga" do
    s = SmtpSetting.instance
    s.change(valid_attrs, by: users(:one))
    s.change({ address: "smtp2.example.com", password: "" }, by: users(:two))
    assert_equal [ "smtp2.example.com", "segredo-123", users(:two) ], [ s.reload.address, s.password, s.updated_by ]
    s.change({ password: "", remove_password: "1" }, by: users(:two))
    assert_nil s.reload.password
  end

  test "to_h nunca leva a senha" do
    SmtpSetting.instance.update!(valid_attrs)
    h = SmtpSetting.current.to_h
    assert h[:passwordSet]
    assert_not_includes h.to_json, "segredo-123"
  end

  test "origem da configuração" do
    with_env("SMTP_ADDRESS" => nil) { assert_equal "none", SmtpSetting.source }
    with_env("SMTP_ADDRESS" => "env.example.com") do
      assert_equal "env", SmtpSetting.source
      SmtpSetting.instance.update!(valid_attrs)
      assert_equal "interface", SmtpSetting.source
    end
  end

  test "porta 465 usa TLS direto; sem usuário não autentica" do
    s = SmtpSetting.new(valid_attrs.merge(port: 465))
    assert_equal [ true, false ], s.to_smtp.values_at(:tls, :enable_starttls_auto)
    s = SmtpSetting.new(valid_attrs.merge(username: nil))
    assert_nil s.to_smtp[:authentication]
    assert s.to_smtp[:enable_starttls_auto]
  end

  private
    def with_env(vars)
      old = vars.keys.to_h { [ it, ENV[it] ] }
      vars.each { |k, v| ENV[k] = v }
      yield
    ensure
      old.each { |k, v| ENV[k] = v }
    end
end
