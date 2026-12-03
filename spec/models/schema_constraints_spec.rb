# frozen_string_literal: true

require "rails_helper"

RSpec.describe "specification database constraints" do
  it "rejects a role outside 0, 1, and 2" do
    user = member!(studio!("Neon Dice Co."), User::PLAYTESTER, "carol@example.com")

    expect {
      ActiveRecord::Base.connection.execute("UPDATE users SET role = 9 WHERE id = #{user.id.to_i}")
    }.to raise_error(ActiveRecord::StatementInvalid)
  end

  it "rejects a second version number for the same game" do
    game = game!(studio!("Neon Dice Co."))
    version!(game, number: 1, status: 0)

    expect {
      ActiveRecord::Base.connection.execute(<<~SQL)
        INSERT INTO rulebook_versions
          (game_project_id, version_number, status, summary, created_at, updated_at)
        VALUES
          (#{game.id.to_i}, 1, 0, 'Duplicate number.', NOW(), NOW())
      SQL
    }.to raise_error(ActiveRecord::StatementInvalid)
  end

  it "stores a new escalation at priority 1 when the column is omitted" do
    game = game!(studio!("Neon Dice Co."))
    combat = mod!(game, "Combat")

    ActiveRecord::Base.connection.execute(<<~SQL)
      INSERT INTO escalations (rule_module_id, severity, created_at, updated_at)
      VALUES (#{combat.id.to_i}, 2, NOW(), NOW())
    SQL

    expect(Escalation.order(:id).last.priority).to eq(1)
  end
end
