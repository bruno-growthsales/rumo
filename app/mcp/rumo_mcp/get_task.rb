module RumoMcp
  class GetTask < MCP::Tool
    tool_name "get_task"
    description "Full details of one task: all fields (including parent_id, starts_on, due_date and child tasks), links to other tasks, blocked_by (open predecessors), earliest dates allowed by the dependencies, subtasks (the tree of child tasks: done, stage, owner, dates, progress and their own subtasks; from_idea_id when it came from an idea), ideas not chosen yet (with scores, score and decision when on), whys (the 5 Whys chain) and root_cause (the marked why or, unmarked, the last one), source_idea (for a subtask made from an idea), recent comments and change history."
    input_schema(properties: { id: { type: "integer" } }, required: [ "id" ])
    annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(id:, server_context:) = RumoMcp.respond(server_context) { |api| api.task(id) }
  end
end
