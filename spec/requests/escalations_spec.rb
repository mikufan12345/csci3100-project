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

  it "accepts an in-studio game filter and rejects a non-numeric id" do
    get "/escalations", params: { game_project_id: game.id }
    expect(response).to have_http_status(:ok)

    get "/escalations", params: { game_project_id: "abc" }
    expect(response).to have_http_status(:not_found)
  end
end
