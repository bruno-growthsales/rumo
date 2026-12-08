# Cadeia do histórico pronta para auditoria externa.
class ActivityExport
  def initialize(project) = @project = project

  def to_h
    logs = @project.activity_logs.to_a
    head = logs.last&.digest.to_s
    {
      format: "rumo-activity-v1",
      project: { id: @project.id, name: @project.name },
      exported_at: Time.current.utc.iso8601,
      count: logs.size,
      head:,
      signature: self.class.sign(@project.id, head),
      entries: logs.map do |l|
        { seq: l.seq, created_at: l.created_at.utc.iso8601, actor_name: l.actor_name, card_id: l.card_id, kind: l.kind,
          what: l.what, from_value: l.from_value, to_value: l.to_value, via: l.via, digest: l.digest }
      end
    }
  end

  def self.sign(project_id, head) = OpenSSL::HMAC.hexdigest("SHA256", Rails.application.key_generator.generate_key("rumo/activity-export"), "#{project_id}:#{head}")

  # Confere a cadeia de um arquivo exportado. Retorna [ok?, mensagem].
  def self.verify(data, check_signature: true)
    prev = ""
    data["entries"].each_with_index do |e, i|
      return [ false, "seq #{e['seq']} fora de ordem" ] unless e["seq"] == i + 1
      payload = [ prev, e["seq"], e["created_at"], e["actor_name"], e["card_id"], e["kind"], e["what"], e["from_value"], e["to_value"], e["via"] ].join("|")
      return [ false, "hash do registro #{e['seq']} não confere" ] unless Digest::SHA256.hexdigest(payload) == e["digest"]
      prev = e["digest"]
    end
    return [ false, "head não confere" ] unless prev == data["head"].to_s
    if check_signature && sign(data.dig("project", "id"), prev) != data["signature"]
      return [ false, "assinatura não confere (exportado por outra instalação?)" ]
    end
    [ true, "#{data['count']} registros íntegros" ]
  end
end
