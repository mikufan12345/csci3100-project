# The constraints in docs/refined_proposal.md section 5 that schema.rb can
# load: required columns, enum checks, one version number per game, and a
# case-insensitive studio name. Cross-table rules stay in the models because
# schema.rb does not restore triggers.
class EnforceSpecificationConstraints < ActiveRecord::Migration[7.1]
  def change
    change_column_null :studios, :name, false
    change_column_null :users, :role, false
    change_column_null :game_projects, :title, false
    change_column_null :rule_modules, :title, false
    change_column_null :rulebook_versions, :version_number, false
    change_column_null :rulebook_versions, :status, false
    change_column_null :rulebook_versions, :summary, false, ""
    change_column_null :playtest_sessions, :playtime_minutes, false, 0
    change_column_null :playtest_sessions, :scenarios_completed, false, 0
    change_column_null :feedbacks, :status, false, 0
    change_column_null :feedbacks, :severity, false, 0
    change_column_null :feedbacks, :comments, false, ""
    change_column_default :escalations, :priority, from: 0, to: 1

    add_index :studios, "LOWER(name)", unique: true, name: "index_studios_on_lower_name"
    add_index :rulebook_versions, [:game_project_id, :version_number],
              unique: true,
              name: "index_rulebook_versions_on_game_and_number"

    add_check_constraint :users, "role IN (0, 1, 2)", name: "users_role_check"
    add_check_constraint :rulebook_versions, "status IN (0, 1, 2)", name: "rulebook_versions_status_check"
    add_check_constraint :feedbacks, "status IN (0, 1, 2, 3)", name: "feedbacks_status_check"
    add_check_constraint :feedbacks, "severity IN (0, 1, 2)", name: "feedbacks_severity_check"
    add_check_constraint :feedbacks, "priority IN (0, 1)", name: "feedbacks_priority_check"
    add_check_constraint :escalations, "severity IN (0, 1, 2)", name: "escalations_severity_check"
    add_check_constraint :escalations, "priority IN (0, 1)", name: "escalations_priority_check"
    add_check_constraint :playtest_sessions, "playtime_minutes >= 0", name: "playtest_sessions_playtime_check"
    add_check_constraint :playtest_sessions, "scenarios_completed >= 0", name: "playtest_sessions_scenarios_check"
  end
end
