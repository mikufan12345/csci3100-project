# frozen_string_literal: true

require "rails_helper"

RSpec.describe "game project permissions", type: :request do
  let(:neon) { studio!("Neon Dice Co.") }
  let(:dragon) { studio!("Dragon's Lair Designs") }
  let(:alice) { member!(neon, User::STUDIO_ADMIN, "alice@example.com") }
  let(:carol) { member!(neon, User::PLAYTESTER, "carol@example.com") }
  let(:foreign_game) { game!(dragon, "Lorebreakers") }

  it "returns 404 when an admin opens another studio's game" do
    sign_in alice
    get game_project_path(foreign_game)
    expect(response).to have_http_status(:not_found)
  end

  it "returns 403 when a playtester creates a game" do
    sign_in carol
    post game_projects_path, params: { game_project: { title: "Sneaky" } }
    expect(response).to have_http_status(:forbidden)
    expect(neon.game_projects.where(title: "Sneaky")).to be_empty
  end

  it "rejects a blank title" do
    sign_in alice

    expect {
      post game_projects_path, params: { game_project: { title: "" } }
    }.not_to change { neon.game_projects.count }

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it "keeps the saved title visible when a rename is blank" do
    sign_in alice
    game = game!(neon, "Gloomhaven Remix")

    patch game_project_path(game), params: { game_project: { title: "" } }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("<h1>Gloomhaven Remix</h1>")
    expect(response.body).to include("<title>Gloomhaven Remix — course demonstration</title>")
    expect(game.reload.title).to eq("Gloomhaven Remix")
  end
end
