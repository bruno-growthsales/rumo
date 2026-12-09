require "test_helper"

class DatabaseBackupTest < ActiveSupport::TestCase
  ENV_BASE = { "BACKUP_S3_BUCKET" => "rumo-backups", "BACKUP_S3_PREFIX" => "rumo" }.freeze
  NOW = Time.utc(2026, 12, 8, 6, 0, 0)

  setup do
    @uploaded = {}
    @client = Aws::S3::Client.new(stub_responses: true)
    @client.stub_responses(:put_object, ->(ctx) { @uploaded[ctx.params[:key]] = ctx.params[:body].read; {} })
    @client.stub_responses(:head_object, ->(ctx) { { content_length: @uploaded[ctx.params[:key]].bytesize } })
    @client.stub_responses(:list_objects_v2, { contents: [] })
  end

  # Troca o pg_dump por um arquivo conhecido: a CI nem sempre tem pg_dump da versão do servidor.
  def backup(env = {})
    DatabaseBackup.new(env: ENV_BASE.merge(env), client: @client, now: NOW).tap do |b|
      b.define_singleton_method(:run_pg_dump) { |path| File.binwrite(path, "PGDMP fake dump") }
    end
  end

  test "envia o dump com a data no nome" do
    key = backup.call
    assert_equal "rumo/rumo_production-20261208T060000Z.dump", key
    assert_equal "PGDMP fake dump", @uploaded[key]
  end

  test "com senha, envia criptografado e o openssl abre" do
    key = backup("BACKUP_PASSPHRASE" => "segredo-forte").call
    assert key.end_with?(".dump.enc")
    assert @uploaded[key].start_with?("Salted__")
    refute_includes @uploaded[key], "PGDMP"

    Dir.mktmpdir do |dir|
      enc = File.join(dir, "b.enc")
      File.binwrite(enc, @uploaded[key])
      out, status = Open3.capture2({ "P" => "segredo-forte" }, "openssl", "enc", "-d", "-aes-256-cbc", "-pbkdf2",
                                   "-iter", DatabaseBackup::ITERATIONS.to_s, "-md", "sha256", "-pass", "env:P", "-in", enc)
      assert status.success?, "openssl não conseguiu abrir o backup"
      assert_equal "PGDMP fake dump", out
    end
  end

  test "sem bucket não faz nada e avisa" do
    error = assert_raises(DatabaseBackup::Error) { DatabaseBackup.new(env: {}, client: @client).call }
    assert_match "BACKUP_S3_BUCKET", error.message
  end

  test "falha se o tamanho enviado não confere" do
    @client.stub_responses(:head_object, { content_length: 1 })
    assert_raises(DatabaseBackup::Error) { backup.call }
  end

  test "apaga os antigos, mas nunca o mais recente" do
    @client.stub_responses(:list_objects_v2, { contents: [
      { key: "rumo/rumo_production-a.dump", last_modified: 40.days.ago, size: 1 },
      { key: "rumo/rumo_production-b.dump", last_modified: 35.days.ago, size: 1 },
      { key: "rumo/rumo_production-c.dump", last_modified: 2.days.ago, size: 1 }
    ] })
    backup.call
    deleted = @client.api_requests.select { |r| r[:operation_name] == :delete_objects }.flat_map { |r| r[:params][:delete][:objects].pluck(:key) }
    assert_equal %w[rumo/rumo_production-a.dump rumo/rumo_production-b.dump], deleted.sort
  end

  test "mesmo velho, o único backup fica" do
    @client.stub_responses(:list_objects_v2, { contents: [ { key: "rumo/rumo_production-a.dump", last_modified: 90.days.ago, size: 1 } ] })
    backup.call
    assert_empty @client.api_requests.select { |r| r[:operation_name] == :delete_objects }
  end

  test "pg_dump de verdade gera um dump válido" do
    version = `pg_dump --version 2>/dev/null`[/\d+/].to_i
    server = ActiveRecord::Base.connection.select_value("SHOW server_version_num").to_i / 10_000
    skip "pg_dump #{version} não serve para o servidor #{server}" if version < server

    Dir.mktmpdir do |dir|
      path = File.join(dir, "dump")
      DatabaseBackup.new(env: ENV_BASE, client: @client).send(:run_pg_dump, path)
      assert_equal "PGDMP", File.binread(path, 5)
    end
  end

  test "job sem bucket não tenta fazer backup" do
    previous = ENV.delete("BACKUP_S3_BUCKET")
    assert_nothing_raised { DatabaseBackupJob.perform_now }
  ensure
    ENV["BACKUP_S3_BUCKET"] = previous if previous
  end

  test "local: grava na pasta, só o dono lê, sem arquivo provisório e sem tocar no S3" do
    Dir.mktmpdir do |dir|
      key = local_backup(dir).call
      path = File.join(dir, key)
      assert_equal "rumo_production-20261208T060000Z.dump", key
      assert_equal "PGDMP fake dump", File.binread(path)
      assert_equal "600", format("%o", File.stat(path).mode & 0o777)
      assert_empty Dir.glob(File.join(dir, "*.part"))
      assert_empty @client.api_requests
    end
  end

  test "local com senha: o openssl abre o arquivo da pasta" do
    Dir.mktmpdir do |dir|
      key = local_backup(dir, "BACKUP_PASSPHRASE" => "segredo-forte").call
      out, status = Open3.capture2({ "P" => "segredo-forte" }, "openssl", "enc", "-d", "-aes-256-cbc", "-pbkdf2",
                                   "-iter", DatabaseBackup::ITERATIONS.to_s, "-md", "sha256", "-pass", "env:P", "-in", File.join(dir, key))
      assert status.success?
      assert_equal "PGDMP fake dump", out
    end
  end

  test "local: apaga os velhos, nunca o mais novo, e lista do mais novo ao mais velho" do
    Dir.mktmpdir do |dir|
      old = File.join(dir, "rumo_production-20260101T060000Z.dump")
      recent = File.join(dir, "rumo_production-20261201T060000Z.dump")
      [ old, recent ].each { File.binwrite(_1, "x") }
      File.utime(90.days.ago.to_time, 90.days.ago.to_time, old)
      File.utime(7.days.ago.to_time, 7.days.ago.to_time, recent)
      other = File.join(dir, "outra-coisa.txt").tap { File.binwrite(_1, "não mexe") }

      key = local_backup(dir).call
      assert_not File.exist?(old)
      assert File.exist?(recent)
      assert File.exist?(other)
      assert_equal [ key, File.basename(recent) ], local_backup(dir).list.map(&:key)
    end
  end

  test "configurado com pasta local ou bucket" do
    with_env("BACKUP_DIR" => "/tmp/x", "BACKUP_S3_BUCKET" => nil) { assert DatabaseBackup.configured? }
    with_env("BACKUP_DIR" => nil, "BACKUP_S3_BUCKET" => nil) { assert_not DatabaseBackup.configured? }
  end

  private
    def local_backup(dir, env = {})
      DatabaseBackup.new(env: { "BACKUP_DIR" => dir }.merge(env), client: @client, now: NOW).tap do |b|
        b.define_singleton_method(:run_pg_dump) { |path| File.binwrite(path, "PGDMP fake dump") }
      end
    end

    def with_env(vars)
      previous = vars.keys.index_with { ENV[_1] }
      vars.each { |k, v| v.nil? ? ENV.delete(k) : ENV[k] = v }
      yield
    ensure
      previous.each { |k, v| v.nil? ? ENV.delete(k) : ENV[k] = v }
    end
end
