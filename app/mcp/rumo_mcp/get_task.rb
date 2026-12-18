module RumoMcp
  class GetTask < MCP::Tool
    tool_name "get_task"
    description "Full details of one task: all fields (including parent_id, starts_on, due_date and child tasks), links to other tasks, blocked_by (open predecessors), earliest dates allowed by the dependencies, subtasks (child tasks with stage, owner, due date and progress), steps (the task's own checklist), ideas/solutions with their steps and assignees, recent comments and change history."
    input_schema(properties: { id: { type: "integer" } }, required: [ "id" ])
    annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(id:, server_context:) = RumoMcp.respond(server_context) { |api| api.task(id) }
  end
end
