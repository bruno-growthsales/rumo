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
      puts "Backup feito: #{DatabaseBackup.new.call}"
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

# Acesso na hora com senha provisória (sem e-mail): também só pelo servidor.
namespace :rumo do
  desc "Permite dar acesso com senha provisória: bin/rails 'rumo:instant_invite[email]'"
  task :instant_invite, [ :email ] => :environment do |_, args|
    user = User.find_by(email_address: args.fetch(:email).strip.downcase) or abort("Nenhuma conta com o e-mail #{args[:email]}")
    user.update!(instant_invite: true)
    puts "#{user.email_address} agora pode dar acesso com senha provisória"
  end

  namespace :instant_invite do
    desc "Tira a permissão: bin/rails 'rumo:instant_invite:revoke[email]'"
    task :revoke, [ :email ] => :environment do |_, args|
      user = User.find_by(email_address: args.fetch(:email).strip.downcase) or abort("Nenhuma conta com o e-mail #{args[:email]}")
      user.update!(instant_invite: false)
      puts "#{user.email_address} não pode mais dar acesso com senha provisória"
    end
  end
end

# Quem edita as metas da empresa (pilares, objetivos, métricas): também só pelo servidor.
namespace :rumo do
  desc "Permite editar as metas da empresa: bin/rails 'rumo:strategist[email]'"
  task :strategist, [ :email ] => :environment do |_, args|
    user = User.find_by(email_address: args.fetch(:email).strip.downcase) or abort("Nenhuma conta com o e-mail #{args[:email]}")
    user.update!(strategist: true)
    puts "#{user.email_address} agora edita as metas da empresa"
  end

  namespace :strategist do
    desc "Tira a permissão: bin/rails 'rumo:strategist:revoke[email]'"
    task :revoke, [ :email ] => :environment do |_, args|
      user = User.find_by(email_address: args.fetch(:email).strip.downcase) or abort("Nenhuma conta com o e-mail #{args[:email]}")
      user.update!(strategist: false)
      puts "#{user.email_address} não edita mais as metas da empresa"
    end
  end
end

namespace :rumo do
  desc "Gera o vetor de significado dos cards dos projetos com IA ligada (os já gerados não recalculam)"
  task embed_cards: :environment do
    abort "Sem chave do OpenRouter: os embeddings vão sempre por ele (OPENROUTER_API_KEY ou Configurações > Sistema)." unless Ai.config.embeddings_available?
    Project.where(ai_enabled: true).find_each do |project|
      project.cards.find_each(&:embed_later)
      puts "#{project.name}: #{project.cards.count} cards na fila"
    end
  end
end
