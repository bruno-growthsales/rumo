module RumoMcp
  class ListProjects < MCP::Tool
    tool_name "list_projects"
    description "List the projects (companies/boards) the user belongs to, with role, flow (problems or tasks), prioritization method (none, ice, rice, matrix, wsjf or moscow) and ICE mode, stage names, areas, members and open task count. Use the ids in the other tools."
    input_schema(properties: {})
    annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    # O protocolo exige um objeto na resposta estruturada; lista solta é rejeitada pelo cliente.
    def self.call(server_context:) = RumoMcp.respond(server_context) { |api| { projects: api.projects } }
  end
end
