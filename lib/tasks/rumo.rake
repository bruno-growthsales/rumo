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
