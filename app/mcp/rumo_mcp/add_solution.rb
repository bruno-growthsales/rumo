module RumoMcp
  class AddSolution < MCP::Tool
    tool_name "add_solution"
    description "Add an idea to a task: an option not chosen yet, optionally with assignees, dates and ICE scores (1-10). Ideas show up in the idea and planning stages of the problems flow (in the tasks flow, only on tasks with ICE on). To choose one, call use_idea: it becomes a subtask. To break work into parts use add_subtask."
    input_schema(
      properties: {
        task_id: { type: "integer" },
        title: { type: "string" },
        assignee_ids: { type: "array", items: { type: "integer" } },
        starts_on: { type: "string", description: "YYYY-MM-DD" }, due_on: { type: "string", description: "YYYY-MM-DD" },
        impact: { type: "integer", minimum: 0, maximum: 10 }, confidence: { type: "integer", minimum: 0, maximum: 10 }, ease: { type: "integer", minimum: 0, maximum: 10 },
        evidence: { type: "string" }
      },
      required: %w[task_id title]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

    def self.call(server_context:, **args) = RumoMcp.respond(server_context) { |api| api.add_solution(**args) }
  end
end
