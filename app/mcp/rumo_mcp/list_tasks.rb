module RumoMcp
  class ListTasks < MCP::Tool
    tool_name "list_tasks"
    description "Search tasks (cards) across one or more projects. Returns stage, owner, parent_id, child tasks, start and due dates, lateness, progress, score and decision in the project's prioritization method (when on) and what is missing to advance."
    input_schema(
      properties: {
        project_ids: { type: "array", items: { type: "integer" }, description: "Projects to include; empty means all of the user's projects" },
        status: { type: "string", enum: TaskApi::STATUSES, description: "open (default), finished, canceled or all" },
        stage: { type: "string", description: "Stage number 0-5 or key: idea, planning, executing, measuring, finished, canceled" },
        mine: { type: "boolean", description: "Only tasks the user owns or is assigned to" },
        person_id: { type: "integer", description: "Only tasks this member owns or is assigned to" },
        late: { type: "boolean", description: "Only overdue tasks" },
        query: { type: "string", description: "Text contained in the title" },
        limit: { type: "integer", minimum: 1, maximum: 200, description: "Default 50" }
      }
    )
    annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(server_context:, **args) = RumoMcp.respond(server_context) { |api| api.tasks(**args) }
  end
end
