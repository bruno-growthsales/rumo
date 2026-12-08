namespace :rumo do
  desc "Confere a cadeia de hashes de um histórico exportado: bin/rails 'rumo:verify[arquivo.json]'"
  task :verify, [ :file ] => :environment do |_, args|
    data = JSON.parse(File.read(args.fetch(:file)))
    ok, message = ActivityExport.verify(data)
    puts(ok ? "OK: #{message}" : "FALHOU: #{message}")
    exit(ok ? 0 : 1)
  end
end
