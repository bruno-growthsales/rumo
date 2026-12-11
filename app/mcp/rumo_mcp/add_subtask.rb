module RumoMcp
  class AddSubtask < MCP::Tool
    tool_name "add_subtask"
    description "Add a subtask to a task (an idea in the idea stage, a solution afterwards), optionally with assignees, dates, ICE scores (1-10) and a list of steps."
    input_schema(
      properties: {
        task_id: { type: "integer" },
        title: { type: "string" },
        assignee_ids: { type: "array", items: { type: "integer" } },
        starts_on: { type: "string", description: "YYYY-MM-DD" }, due_on: { type: "string", description: "YYYY-MM-DD" },
        impact: { type: "integer", minimum: 0, maximum: 10 }, confidence: { type: "integer", minimum: 0, maximum: 10 }, ease: { type: "integer", minimum: 0, maximum: 10 },
        evidence: { type: "string" },
        steps: { type: "array", items: { type: "string" }, description: "Step titles, in order" }
      },
      required: %w[task_id title]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    def self.call(server_context:, **args) = RumoMcp.respond(server_context) { |api| api.add_subtask(**args) }
  end
end
