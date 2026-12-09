namespace :rumo do
  desc "Confere a cadeia de hashes de um histórico exportado: bin/rails 'rumo:verify[arquivo.json]'"
  task :verify, [ :file ] => :environment do |_, args|
    data = JSON.parse(File.read(args.fetch(:file)))
    ok, message = ActivityExport.verify(data)
    puts(ok ? "OK: #{message}" : "FALHOU: #{message}")
    exit(ok ? 0 : 1)
  end
end

namespace :rumo do
  namespace :backup do
    desc "Faz o backup do banco agora: bin/rails rumo:backup:now"
    task now: :environment do
      puts "Backup enviado: #{DatabaseBackup.new.call}"
    end

    desc "Lista os backups no storage: bin/rails rumo:backup:list"
    task list: :environment do
      DatabaseBackup.new.list.each { |o| puts "#{o.last_modified.iso8601}  #{(o.size / 1.megabyte.to_f).round(1)} MB  #{o.key}" }
    end
  end
end

# Admin do sistema (instância): só por aqui, rodando no servidor. Nada de conceder por
# e-mail (variável ou cadastro): o Rumo não confirma e-mail, e quem cadastrasse o
# endereço antes do dono viraria admin.
namespace :rumo do
  desc "Torna alguém admin do sistema: bin/rails 'rumo:system_admin[email]'"
  task :system_admin, [ :email ] => :environment do |_, args|
    user = User.find_by(email_address: args.fetch(:email).strip.downcase) or abort("Nenhuma conta com o e-mail #{args[:email]}")
    user.update!(system_admin: true)
    puts "#{user.email_address} agora é admin do sistema"
  end

  namespace :system_admin do
    desc "Tira o acesso de admin do sistema: bin/rails 'rumo:system_admin:revoke[email]'"
    task :revoke, [ :email ] => :environment do |_, args|
      user = User.find_by(email_address: args.fetch(:email).strip.downcase) or abort("Nenhuma conta com o e-mail #{args[:email]}")
      user.update!(system_admin: false)
      puts "#{user.email_address} não é mais admin do sistema"
    end
  end
end
