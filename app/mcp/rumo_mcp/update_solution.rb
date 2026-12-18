module RumoMcp
  class UpdateSolution < MCP::Tool
    tool_name "update_solution"
    description "Change an idea/solution: mark done, blocked or in use (chosen), or edit title, assignees, dates and ICE scores. Send only what changes. Subtasks are tasks: change them with update_task."
    input_schema(
      properties: {
        id: { type: "integer" },
        done: { type: "boolean" }, blocked: { type: "boolean" }, in_use: { type: "boolean" },
        title: { type: "string" },
        assignee_ids: { type: "array", items: { type: "integer" } },
        starts_on: { type: "string" }, due_on: { type: "string" },
        impact: { type: "integer", minimum: 0, maximum: 10 }, confidence: { type: "integer", minimum: 0, maximum: 10 }, ease: { type: "integer", minimum: 0, maximum: 10 },
        evidence: { type: "string" }
      },
      required: [ "id" ]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(id:, server_context:, **args) = RumoMcp.respond(server_context) { |api| api.update_solution(id:, **args) }
  end
end
