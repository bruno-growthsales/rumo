module RumoMcp
  class GetGantt < MCP::Tool
    tool_name "get_gantt"
    description "Schedule (Gantt) of a project: every open task with starts_on/due_date (null when undated), parent_id for the hierarchy, " \
                "late flag, the blocking dependencies between them (type fs/ss/ff/sf and lag_days), the critical path (CPM over " \
                "finish-to-start links, durations from the dates; ids in order) and conflicts (tasks starting before their " \
                "dependencies allow, with the earliest dates). Fix conflicts with set_dates (push_dependents: true moves successors)."
    input_schema(properties: { project_id: { type: "integer" } }, required: [ "project_id" ])
    annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(project_id:, server_context:) = RumoMcp.respond(server_context) { |api| api.gantt(project_id:) }
  end
end
