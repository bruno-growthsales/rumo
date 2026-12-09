require "open3"

# Backup do banco principal: pg_dump, criptografia opcional e envio para um
# storage compatível com S3. Só o rumo_production importa; cache, fila e cable
# se refazem sozinhos. Restauração em docs/deploy.md.
class DatabaseBackup
  class Error < StandardError; end

  # Mesmo formato do `openssl enc -aes-256-cbc -pbkdf2 -md sha256`, para
  # restaurar só com o openssl, sem o Rumo.
  ITERATIONS = 200_000
  CHUNK = 1.megabyte

  def self.configured? = ENV["BACKUP_S3_BUCKET"].present?

  def initialize(env: ENV, client: nil, now: Time.current)
    @env = env
    @client = client
    @now = now
  end

  # Gera, envia e apaga os antigos. Devolve a chave do arquivo enviado.
  def call
    raise Error, "Defina BACKUP_S3_BUCKET para fazer backup" unless bucket.present?

    Dir.mktmpdir("rumo-backup") do |dir|
      dump = File.join(dir, "dump")
      run_pg_dump(dump)
      file = passphrase.present? ? encrypt(dump, File.join(dir, "dump.enc")) : dump
      upload(file)
    end
    prune
    key
  end

  def key
    name = "rumo_production-#{@now.utc.strftime('%Y%m%dT%H%M%SZ')}.dump"
    name += ".enc" if passphrase.present?
    [ prefix, name ].compact_blank.join("/")
  end

  # Lista os backups, do mais novo para o mais antigo.
  def list
    objects.sort_by(&:last_modified).reverse
  end

  # Grava o arquivo criptografado com sal aleatório, em pedaços (não carrega o dump na memória).
  def encrypt(source, target)
    salt = SecureRandom.random_bytes(8)
    material = OpenSSL::KDF.pbkdf2_hmac(passphrase, salt:, iterations: ITERATIONS, length: 48, hash: "sha256")
    cipher = OpenSSL::Cipher.new("aes-256-cbc").encrypt
    cipher.key = material[0, 32]
    cipher.iv = material[32, 16]
    File.open(target, "wb") do |out|
      out.write("Salted__", salt)
      File.open(source, "rb") { |input| out.write(cipher.update(input.read(CHUNK))) until input.eof? }
      out.write(cipher.final)
    end
    target
  end

  private
    def bucket = @env["BACKUP_S3_BUCKET"]
    def prefix = @env.fetch("BACKUP_S3_PREFIX", "rumo")
    def passphrase = @env["BACKUP_PASSPHRASE"]
    def keep_days = @env.fetch("BACKUP_KEEP_DAYS", 30).to_i

    def client
      @client ||= Aws::S3::Client.new(
        region: @env.fetch("BACKUP_S3_REGION", "auto"),
        endpoint: @env["BACKUP_S3_ENDPOINT"].presence,
        access_key_id: @env["BACKUP_S3_ACCESS_KEY_ID"],
        secret_access_key: @env["BACKUP_S3_SECRET_ACCESS_KEY"],
        force_path_style: @env["BACKUP_S3_FORCE_PATH_STYLE"] == "true"
      )
    end

    # Senha via PGPASSWORD, nunca na linha de comando (apareceria no ps).
    def run_pg_dump(path)
      db = ActiveRecord::Base.connection_db_config.configuration_hash
      env = { "PGPASSWORD" => db[:password].to_s }
      conn = { "--host" => db[:host], "--port" => db[:port], "--username" => db[:username] }.compact_blank
      args = [ "pg_dump", "--format=custom", "--no-owner", "--file", path, *conn.flat_map { |k, v| [ k, v.to_s ] }, db[:database].to_s ]
      _out, err, status = Open3.capture3(env, *args)
      raise Error, "pg_dump falhou: #{err.strip}" unless status.success?
    end

    def upload(path)
      Aws::S3::TransferManager.new(client:).upload_file(path, bucket:, key:)
      size = client.head_object(bucket:, key:).content_length
      raise Error, "Backup enviado com tamanho diferente (#{size} de #{File.size(path)} bytes)" unless size == File.size(path)
    end

    def objects
      client.list_objects_v2(bucket:, prefix: [ prefix, "rumo_production-" ].compact_blank.join("/")).flat_map(&:contents)
    end

    # Apaga os mais velhos que BACKUP_KEEP_DAYS, mas nunca o último.
    def prune
      return unless keep_days.positive?
      old = list.drop(1).select { |o| o.last_modified < keep_days.days.ago }
      old.each_slice(1000) { |batch| client.delete_objects(bucket:, delete: { objects: batch.map { |o| { key: o.key } } }) }
    end
end
