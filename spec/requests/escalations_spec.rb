# frozen_string_literal

require "rails_helper"

RSpec.describe "escalation report", type: :request do
  let(:neon) { studio!("Neon Dice Co.") }
  let(:dragon) { studio!("Dragon's Lair Designs") }
  let(:alice) { member!(neon, User::STUDIO_ADMIN, "alice@example.com") }
  let(:game) { game!(neon) }
  let(:foreign_game) { game!(dragon, "Lorebreakers") }

  before do
    sign_in alice
  end

  it "returns 404 for a foreign game filter" do
    get "/escalations", params: { game_project_id: foreign_game.id }
    expect(response).to have_http_status(:not_found)
  end

  it "returns 404 for a missing game filter" do
    get "/escalations", params: { game_project_id: 999_999 }
    expect(response).to have_http_status(:not_found)
  end

  it "counts playtesters for every row in one grouped query" do
    combat = mod!(game, "Combat")
    magic = mod!(game, "Magic")
    Escalation.create!(rule_module: combat, severity: 2)
    Escalation.create!(rule_module: magic, severity: 1)
    frank = member!(neon, User::PLAYTESTER, "frank@example.com")
    public_version = version!(game, number: 1, status: RulebookVersion::STATUS_PUBLIC)
    feedback!(session!(alice, public_version), combat, comments: "Alice on combat.", severity: 2)
    feedback!(session!(frank, public_version), combat, comments: "Frank on combat.", severity: 2)

    queries = []
    callback = lambda do |_event, _start, _finish, _id, payload|
      queries << payload[:sql].to_s
    end
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      get "/escalations"
    end

    count_queries = queries.select { |sql| sql.match?(/count/i) && sql.match?(/user_id/i) && sql.match?(/feedbacks/i) }
    expect(count_queries.size).to eq(1)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("<td>2</td>")
    expect(response.body).to include("<td>0</td>")
  end

  it "accepts an in-studio game filter and rejects a non-numeric id" do
    get "/escalations", params: { game_project_id: game.id }
    expect(response).to have_http_status(:ok)

    get "/escalations", params: { game_project_id: "abc" }
    expect(response).to have_http_status(:not_found)
  end
end
