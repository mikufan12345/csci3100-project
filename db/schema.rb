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

ActiveRecord::Schema[7.1].define(version: 2026_12_02_180000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "plpgsql"

  create_table "escalations", force: :cascade do |t|
    t.bigint "rule_module_id", null: false
    t.integer "severity", null: false
    t.integer "priority", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["rule_module_id", "severity"], name: "index_escalations_on_rule_module_id_and_severity", unique: true
    t.index ["rule_module_id"], name: "index_escalations_on_rule_module_id"
    t.check_constraint "priority = ANY (ARRAY[0, 1])", name: "escalations_priority_check"
    t.check_constraint "severity = ANY (ARRAY[0, 1, 2])", name: "escalations_severity_check"
  end

  create_table "feedbacks", force: :cascade do |t|
    t.bigint "playtest_session_id", null: false
    t.bigint "rule_module_id", null: false
    t.integer "status", null: false
    t.text "comments", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "severity", null: false
    t.integer "priority", default: 0, null: false
    t.bigint "escalation_id"
    t.index ["escalation_id"], name: "index_feedbacks_on_escalation_id"
    t.index ["playtest_session_id"], name: "index_feedbacks_on_playtest_session_id"
    t.index ["rule_module_id"], name: "index_feedbacks_on_rule_module_id"
    t.check_constraint "priority = ANY (ARRAY[0, 1])", name: "feedbacks_priority_check"
    t.check_constraint "severity = ANY (ARRAY[0, 1, 2])", name: "feedbacks_severity_check"
    t.check_constraint "status = ANY (ARRAY[0, 1, 2, 3])", name: "feedbacks_status_check"
  end

  create_table "game_projects", force: :cascade do |t|
    t.bigint "studio_id", null: false
    t.string "title", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["studio_id"], name: "index_game_projects_on_studio_id"
  end

  create_table "playtest_sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "rulebook_version_id", null: false
    t.integer "playtime_minutes", null: false
    t.integer "scenarios_completed", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["rulebook_version_id"], name: "index_playtest_sessions_on_rulebook_version_id"
    t.index ["user_id"], name: "index_playtest_sessions_on_user_id"
    t.check_constraint "playtime_minutes >= 0", name: "playtest_sessions_playtime_check"
    t.check_constraint "scenarios_completed >= 0", name: "playtest_sessions_scenarios_check"
  end

  create_table "rule_modules", force: :cascade do |t|
    t.bigint "game_project_id", null: false
    t.string "title", null: false
    t.boolean "deprecated", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "replaced_by_id"
    t.index ["game_project_id"], name: "index_rule_modules_on_game_project_id"
    t.index ["replaced_by_id"], name: "index_rule_modules_on_replaced_by_id"
  end

  create_table "rulebook_inclusions", force: :cascade do |t|
    t.bigint "rulebook_version_id", null: false
    t.bigint "rule_module_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["rule_module_id"], name: "index_rulebook_inclusions_on_rule_module_id"
    t.index ["rulebook_version_id", "rule_module_id"], name: "index_rulebook_inclusions_on_version_and_module", unique: true
    t.index ["rulebook_version_id"], name: "index_rulebook_inclusions_on_rulebook_version_id"
  end

  create_table "rulebook_versions", force: :cascade do |t|
    t.bigint "game_project_id", null: false
    t.integer "version_number", null: false
    t.integer "status", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "summary", null: false
    t.index ["game_project_id", "version_number"], name: "index_rulebook_versions_on_game_and_number", unique: true
    t.index ["game_project_id"], name: "index_rulebook_versions_on_game_project_id"
    t.index ["game_project_id"], name: "index_rulebook_versions_one_public_per_game", unique: true, where: "(status = 1)"
    t.check_constraint "status = ANY (ARRAY[0, 1, 2])", name: "rulebook_versions_status_check"
  end

  create_table "studios", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((name)::text)", name: "index_studios_on_lower_name", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "role", null: false
    t.bigint "studio_id", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["studio_id"], name: "index_users_on_studio_id"
    t.check_constraint "role = ANY (ARRAY[0, 1, 2])", name: "users_role_check"
  end

  add_foreign_key "feedbacks", "playtest_sessions"
  add_foreign_key "feedbacks", "rule_modules"
  add_foreign_key "game_projects", "studios"
  add_foreign_key "playtest_sessions", "rulebook_versions"
  add_foreign_key "playtest_sessions", "users"
  add_foreign_key "rule_modules", "game_projects"
  add_foreign_key "rule_modules", "rule_modules", column: "replaced_by_id"
  add_foreign_key "rulebook_inclusions", "rule_modules"
  add_foreign_key "rulebook_inclusions", "rulebook_versions"
  add_foreign_key "rulebook_versions", "game_projects"
  add_foreign_key "users", "studios"
end
