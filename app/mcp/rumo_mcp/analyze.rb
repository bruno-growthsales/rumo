module RumoMcp
  class Analyze < MCP::Tool
    tool_name "analyze"
    description "Health overview per project and in total: open tasks by stage, late tasks, blocked and unassigned subtasks (open subtasks of tasks being planned or executed), tasks ready to advance, stale tasks (no change in 14 days), unscored ideas, throughput in the last 30 days, hit rate and workload per person."
    input_schema(properties: { project_ids: { type: "array", items: { type: "integer" }, description: "Empty means all of the user's projects" } })
    annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(server_context:, project_ids: nil) = RumoMcp.respond(server_context) { |api| api.analyze(project_ids:) }
  end
end
