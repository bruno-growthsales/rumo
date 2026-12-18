module RumoMcp
  class UpdateTask < MCP::Tool
    tool_name "update_task"
    description "Change fields of a task. Send only the fields to change; empty string clears a field. Dates are YYYY-MM-DD (due_date not before starts_on); parent_id moves the task under another task of the same project (null makes it a root task; cycles are refused); hit is 'hit' or 'missed'; ice_enabled true/false turns the idea score on/off for this task (the method comes from the project) (null follows the project)."
    input_schema(
      properties: {
        id: { type: "integer" },
        title: { type: "string" }, description: { type: "string" },
        area_id: { type: [ "integer", "null" ] }, exec_area_id: { type: [ "integer", "null" ] }, owner_id: { type: [ "integer", "null" ] },
        parent_id: { type: [ "integer", "null" ] }, starts_on: { type: "string" }, due_date: { type: "string" }, kpi: { type: "string" }, goal: { type: "string" }, pivot: { type: "string" },
        measure_start: { type: "string" }, measure_end: { type: "string" },
        impediments: { type: "string" }, delivery: { type: "string" }, evidence_data: { type: "string" },
        result_real: { type: "string" }, hit: { type: "string", enum: [ "hit", "missed", "" ] }, learned: { type: "string" },
        ice_enabled: { type: [ "boolean", "null" ] },
        estimate_hours: { type: [ "number", "null" ], description: "Estimated hours, compared with the logged time in get_time_report" }
      },
      required: [ "id" ]
    )
    annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

    def self.call(id:, server_context:, **fields) = RumoMcp.respond(server_context) { |api| api.update_task(id:, **fields) }
  end
end
