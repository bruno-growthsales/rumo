# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_23_110000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pg_trgm"
  enable_extension "vector"

  create_table "activity_logs", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "card_id"
    t.bigint "solution_id"
    t.bigint "actor_id"
    t.integer "seq", null: false
    t.string "actor_name", null: false
    t.string "kind", null: false
    t.string "what", null: false
    t.text "from_value"
    t.text "to_value"
    t.string "via"
    t.integer "stage"
    t.string "digest", null: false
    t.datetime "created_at", null: false
    t.index ["actor_id"], name: "index_activity_logs_on_actor_id"
    t.index ["card_id"], name: "index_activity_logs_on_card_id"
    t.index ["project_id", "seq"], name: "index_activity_logs_on_project_id_and_seq", unique: true
    t.index ["project_id", "what"], name: "index_activity_logs_on_project_id_and_what"
    t.index ["project_id"], name: "index_activity_logs_on_project_id"
    t.index ["solution_id"], name: "index_activity_logs_on_solution_id"
  end

  create_table "ai_settings", force: :cascade do |t|
    t.string "provider"
    t.text "anthropic_api_key"
    t.text "openrouter_api_key"
    t.string "model_fast"
    t.string "model_smart"
    t.bigint "updated_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["updated_by_id"], name: "index_ai_settings_on_updated_by_id"
    t.check_constraint "id = 1", name: "ai_settings_singleton"
  end

  create_table "ai_usages", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "user_id"
    t.string "task", null: false
    t.string "model", null: false
    t.integer "tokens_in", default: 0, null: false
    t.integer "tokens_out", default: 0, null: false
    t.decimal "cost_cents", precision: 12, scale: 4, default: "0.0", null: false
    t.datetime "created_at", null: false
    t.index ["project_id", "created_at"], name: "index_ai_usages_on_project_id_and_created_at"
    t.index ["project_id"], name: "index_ai_usages_on_project_id"
    t.index ["user_id"], name: "index_ai_usages_on_user_id"
  end

  create_table "api_tokens", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "name", null: false
    t.string "token_digest", null: false
    t.datetime "last_used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "agent", default: false, null: false
    t.index ["token_digest"], name: "index_api_tokens_on_token_digest", unique: true
    t.index ["user_id"], name: "index_api_tokens_on_user_id"
  end

  create_table "areas", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.string "name", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id", "name"], name: "index_areas_on_project_id_and_name", unique: true
    t.index ["project_id"], name: "index_areas_on_project_id"
  end

  create_table "assignments", force: :cascade do |t|
    t.string "assignable_type", null: false
    t.bigint "assignable_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assignable_type", "assignable_id", "user_id"], name: "index_assignments_unique", unique: true
    t.index ["assignable_type", "assignable_id"], name: "index_assignments_on_assignable"
    t.index ["user_id"], name: "index_assignments_on_user_id"
  end

  create_table "avatars", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "content_type", null: false
    t.binary "data", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_avatars_on_user_id", unique: true
  end

  create_table "card_embeddings", force: :cascade do |t|
    t.bigint "card_id", null: false
    t.string "model", null: false
    t.string "content_hash", null: false
    t.vector "embedding", limit: 1536, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_id"], name: "index_card_embeddings_on_card_id", unique: true
    t.index ["embedding"], name: "index_card_embeddings_on_embedding", opclass: :vector_cosine_ops, using: :hnsw
  end

  create_table "card_links", force: :cascade do |t|
    t.bigint "from_card_id", null: false
    t.bigint "to_card_id", null: false
    t.string "kind", default: "blocks", null: false
    t.string "dependency"
    t.integer "lag_days", default: 0, null: false
    t.bigint "creator_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["creator_id"], name: "index_card_links_on_creator_id"
    t.index ["from_card_id", "to_card_id"], name: "index_card_links_on_from_card_id_and_to_card_id", unique: true
    t.index ["from_card_id"], name: "index_card_links_on_from_card_id"
    t.index ["to_card_id"], name: "index_card_links_on_to_card_id"
    t.check_constraint "from_card_id <> to_card_id", name: "card_links_not_self"
  end

  create_table "card_metrics", force: :cascade do |t|
    t.bigint "card_id", null: false
    t.bigint "metric_id", null: false
    t.boolean "proposed", default: false, null: false
    t.string "batch_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["batch_id"], name: "index_card_metrics_on_batch_id"
    t.index ["card_id", "metric_id"], name: "index_card_metrics_on_card_id_and_metric_id", unique: true
    t.index ["card_id"], name: "index_card_metrics_on_card_id"
    t.index ["metric_id"], name: "index_card_metrics_on_metric_id"
  end

  create_table "cards", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "creator_id"
    t.bigint "owner_id"
    t.bigint "area_id"
    t.bigint "exec_area_id"
    t.bigint "origin_card_id"
    t.integer "stage", default: 0, null: false
    t.integer "position", default: 0, null: false
    t.string "title", null: false
    t.string "impact"
    t.string "kpi"
    t.string "goal"
    t.string "pivot"
    t.date "measure_start"
    t.date "measure_end"
    t.text "impediments"
    t.text "delivery"
    t.text "evidence_data"
    t.string "result_real"
    t.string "hit"
    t.text "learned"
    t.string "cancel_reason"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "due_date"
    t.boolean "ice_enabled"
    t.bigint "parent_id"
    t.date "starts_on"
    t.decimal "estimate_hours", precision: 7, scale: 2
    t.bigint "solution_id"
    t.index "translate(lower((title)::text), 'áàâãäéèêëíìîïóòôõöúùûüçñ'::text, 'aaaaaeeeeiiiiooooouuuucn'::text) gin_trgm_ops", name: "index_cards_on_normalized_title_trgm", using: :gin
    t.index ["area_id"], name: "index_cards_on_area_id"
    t.index ["creator_id"], name: "index_cards_on_creator_id"
    t.index ["exec_area_id"], name: "index_cards_on_exec_area_id"
    t.index ["origin_card_id"], name: "index_cards_on_origin_card_id"
    t.index ["owner_id"], name: "index_cards_on_owner_id"
    t.index ["parent_id"], name: "index_cards_on_parent_id"
    t.index ["project_id", "stage", "position"], name: "index_cards_on_project_id_and_stage_and_position"
    t.index ["project_id"], name: "index_cards_on_project_id"
    t.index ["solution_id"], name: "index_cards_on_solution_id"
    t.index ["title"], name: "index_cards_on_title_trgm", opclass: :gin_trgm_ops, using: :gin
  end

  create_table "comments", force: :cascade do |t|
    t.bigint "card_id", null: false
    t.bigint "user_id", null: false
    t.text "body", null: false
    t.bigint "mentioned_user_ids", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["body"], name: "index_comments_on_body_trgm", opclass: :gin_trgm_ops, using: :gin
    t.index ["card_id"], name: "index_comments_on_card_id"
    t.index ["mentioned_user_ids"], name: "index_comments_on_mentioned_user_ids", using: :gin
    t.index ["user_id"], name: "index_comments_on_user_id"
  end

  create_table "memberships", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "user_id", null: false
    t.bigint "area_id"
    t.string "role", default: "colaborador", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "accepted_at"
    t.bigint "invited_by_id"
    t.index ["area_id"], name: "index_memberships_on_area_id"
    t.index ["invited_by_id"], name: "index_memberships_on_invited_by_id"
    t.index ["project_id", "user_id"], name: "index_memberships_on_project_id_and_user_id", unique: true
    t.index ["project_id"], name: "index_memberships_on_project_id"
    t.index ["user_id"], name: "index_memberships_on_user_id"
  end

  create_table "metric_readings", force: :cascade do |t|
    t.bigint "metric_id", null: false
    t.bigint "author_id"
    t.string "author_name", null: false
    t.decimal "value", precision: 20, scale: 4, null: false
    t.date "read_on", null: false
    t.string "via"
    t.datetime "created_at", null: false
    t.index ["author_id"], name: "index_metric_readings_on_author_id"
    t.index ["metric_id", "read_on"], name: "index_metric_readings_on_metric_id_and_read_on"
    t.index ["metric_id"], name: "index_metric_readings_on_metric_id"
  end

  create_table "metrics", force: :cascade do |t|
    t.bigint "objective_id"
    t.bigint "parent_id"
    t.string "name", null: false
    t.string "unit"
    t.decimal "start_value", precision: 20, scale: 4, default: "0.0", null: false
    t.decimal "target_value", precision: 20, scale: 4, null: false
    t.date "start_on"
    t.date "due_on"
    t.string "direction", default: "up", null: false
    t.boolean "proposed", default: false, null: false
    t.string "batch_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["batch_id"], name: "index_metrics_on_batch_id"
    t.index ["objective_id"], name: "index_metrics_on_objective_id"
    t.index ["parent_id"], name: "index_metrics_on_parent_id"
  end

  create_table "notification_preferences", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "kind", null: false
    t.boolean "bell", default: true, null: false
    t.boolean "mail", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "kind"], name: "index_notification_preferences_on_user_id_and_kind", unique: true
    t.index ["user_id"], name: "index_notification_preferences_on_user_id"
  end

  create_table "notification_reads", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "key", null: false
    t.datetime "created_at", null: false
    t.index ["user_id", "key"], name: "index_notification_reads_on_user_id_and_key", unique: true
    t.index ["user_id"], name: "index_notification_reads_on_user_id"
  end

  create_table "objectives", force: :cascade do |t|
    t.bigint "pillar_id"
    t.bigint "owner_id"
    t.string "title", null: false
    t.date "due_on"
    t.string "status", default: "on_track", null: false
    t.integer "position", default: 0, null: false
    t.boolean "proposed", default: false, null: false
    t.string "batch_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["batch_id"], name: "index_objectives_on_batch_id"
    t.index ["owner_id"], name: "index_objectives_on_owner_id"
    t.index ["pillar_id"], name: "index_objectives_on_pillar_id"
  end

  create_table "pillars", force: :cascade do |t|
    t.string "name", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "projects", force: :cascade do |t|
    t.string "name", null: false
    t.string "ice_mode", default: "media", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "board", default: {}, null: false
    t.string "flow", default: "problems", null: false
    t.string "lock_mode", default: "warn", null: false
    t.integer "status_stale_days", default: 3, null: false
    t.string "prioritization", default: "ice", null: false
    t.boolean "require_root_cause", default: false, null: false
    t.boolean "ai_enabled", default: false, null: false
    t.integer "ai_monthly_limit_cents"
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "smtp_settings", force: :cascade do |t|
    t.string "address"
    t.integer "port", default: 587, null: false
    t.string "username"
    t.text "password"
    t.string "authentication", default: "plain", null: false
    t.boolean "enable_starttls", default: true, null: false
    t.string "from_address"
    t.bigint "updated_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["updated_by_id"], name: "index_smtp_settings_on_updated_by_id"
    t.check_constraint "id = 1", name: "smtp_settings_singleton"
  end

  create_table "solutions", force: :cascade do |t|
    t.bigint "card_id", null: false
    t.string "title", null: false
    t.integer "impact", default: 0, null: false
    t.integer "confidence", default: 0, null: false
    t.integer "ease", default: 0, null: false
    t.string "evidence"
    t.boolean "in_use", default: false, null: false
    t.boolean "done", default: false, null: false
    t.boolean "blocked", default: false, null: false
    t.date "starts_on"
    t.date "due_on"
    t.string "ready_criteria"
    t.string "fallback_plan"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "discarded_at"
    t.integer "reach"
    t.decimal "effort", precision: 10, scale: 2
    t.integer "urgency"
    t.integer "risk_reduction"
    t.string "moscow"
    t.index ["card_id"], name: "index_solutions_on_card_id"
    t.index ["discarded_at"], name: "index_solutions_on_discarded_at"
    t.index ["title"], name: "index_solutions_on_title_trgm", opclass: :gin_trgm_ops, using: :gin
  end

  create_table "status_requests", force: :cascade do |t|
    t.bigint "card_id", null: false
    t.bigint "user_id", null: false
    t.datetime "answered_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_id", "user_id"], name: "index_status_requests_open", unique: true, where: "(answered_at IS NULL)"
    t.index ["card_id"], name: "index_status_requests_on_card_id"
    t.index ["user_id"], name: "index_status_requests_on_user_id"
  end

  create_table "status_updates", force: :cascade do |t|
    t.bigint "card_id", null: false
    t.bigint "user_id"
    t.string "author_name", null: false
    t.string "health", null: false
    t.string "note"
    t.datetime "created_at", null: false
    t.index ["card_id", "created_at"], name: "index_status_updates_on_card_id_and_created_at"
    t.index ["card_id"], name: "index_status_updates_on_card_id"
    t.index ["user_id"], name: "index_status_updates_on_user_id"
  end

  create_table "strategy_logs", force: :cascade do |t|
    t.integer "seq", null: false
    t.bigint "objective_id"
    t.bigint "project_id"
    t.boolean "proposed", default: false, null: false
    t.string "subject_type", null: false
    t.bigint "subject_id"
    t.string "label"
    t.string "what", null: false
    t.text "from_value"
    t.text "to_value"
    t.bigint "actor_id"
    t.string "actor_name", null: false
    t.string "via"
    t.string "digest", null: false
    t.datetime "created_at", null: false
    t.index ["actor_id"], name: "index_strategy_logs_on_actor_id"
    t.index ["objective_id"], name: "index_strategy_logs_on_objective_id"
    t.index ["seq"], name: "index_strategy_logs_on_seq", unique: true
  end

  create_table "time_entries", force: :cascade do |t|
    t.bigint "card_id", null: false
    t.bigint "user_id", null: false
    t.datetime "started_at", null: false
    t.datetime "ended_at"
    t.string "source", default: "timer", null: false
    t.string "via"
    t.string "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_id", "started_at"], name: "index_time_entries_on_card_id_and_started_at"
    t.index ["card_id"], name: "index_time_entries_on_card_id"
    t.index ["user_id"], name: "index_time_entries_on_user_id"
    t.index ["user_id"], name: "index_time_entries_one_running_per_user", unique: true, where: "(ended_at IS NULL)"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.string "name", null: false
    t.string "job"
    t.string "color", default: "cinza", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "locale"
    t.boolean "system_admin", default: false, null: false
    t.string "avatar_version"
    t.string "avatar_initials"
    t.boolean "instant_invite", default: false, null: false
    t.boolean "invite_password", default: false, null: false
    t.boolean "strategist", default: false, null: false
    t.date "weekly_digest_on"
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  create_table "whys", force: :cascade do |t|
    t.bigint "card_id", null: false
    t.integer "position", default: 0, null: false
    t.string "body", null: false
    t.boolean "root", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_id"], name: "index_whys_on_card_id"
    t.index ["card_id"], name: "index_whys_one_root_per_card", unique: true, where: "root"
  end

  add_foreign_key "activity_logs", "cards"
  add_foreign_key "activity_logs", "projects"
  add_foreign_key "activity_logs", "solutions", on_delete: :nullify
  add_foreign_key "activity_logs", "users", column: "actor_id"
  add_foreign_key "ai_settings", "users", column: "updated_by_id", on_delete: :nullify
  add_foreign_key "ai_usages", "projects"
  add_foreign_key "ai_usages", "users", on_delete: :nullify
  add_foreign_key "api_tokens", "users"
  add_foreign_key "areas", "projects"
  add_foreign_key "assignments", "users"
  add_foreign_key "avatars", "users"
  add_foreign_key "card_embeddings", "cards", on_delete: :cascade
  add_foreign_key "card_links", "cards", column: "from_card_id", on_delete: :cascade
  add_foreign_key "card_links", "cards", column: "to_card_id", on_delete: :cascade
  add_foreign_key "card_links", "users", column: "creator_id", on_delete: :nullify
  add_foreign_key "card_metrics", "cards"
  add_foreign_key "card_metrics", "metrics"
  add_foreign_key "cards", "areas"
  add_foreign_key "cards", "areas", column: "exec_area_id"
  add_foreign_key "cards", "cards", column: "origin_card_id"
  add_foreign_key "cards", "cards", column: "parent_id"
  add_foreign_key "cards", "projects"
  add_foreign_key "cards", "solutions"
  add_foreign_key "cards", "users", column: "creator_id"
  add_foreign_key "cards", "users", column: "owner_id"
  add_foreign_key "comments", "cards"
  add_foreign_key "comments", "users"
  add_foreign_key "memberships", "areas"
  add_foreign_key "memberships", "projects"
  add_foreign_key "memberships", "users"
  add_foreign_key "memberships", "users", column: "invited_by_id", on_delete: :nullify
  add_foreign_key "metric_readings", "metrics"
  add_foreign_key "metric_readings", "users", column: "author_id"
  add_foreign_key "metrics", "metrics", column: "parent_id"
  add_foreign_key "metrics", "objectives"
  add_foreign_key "notification_preferences", "users"
  add_foreign_key "notification_reads", "users"
  add_foreign_key "objectives", "pillars"
  add_foreign_key "objectives", "users", column: "owner_id"
  add_foreign_key "sessions", "users"
  add_foreign_key "smtp_settings", "users", column: "updated_by_id", on_delete: :nullify
  add_foreign_key "solutions", "cards"
  add_foreign_key "status_requests", "cards", on_delete: :cascade
  add_foreign_key "status_requests", "users", on_delete: :cascade
  add_foreign_key "status_updates", "cards", on_delete: :cascade
  add_foreign_key "status_updates", "users", on_delete: :nullify
  add_foreign_key "time_entries", "cards"
  add_foreign_key "time_entries", "users"
  add_foreign_key "whys", "cards"
end
