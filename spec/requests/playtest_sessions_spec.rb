# frozen_string_literal: true

require "rails_helper"

RSpec.describe "session logging", type: :request do
  let(:neon) { studio!("Neon Dice Co.") }
  let(:carol) { member!(neon, User::PLAYTESTER, "carol@example.com") }
  let(:game) { game!(neon) }
  let(:combat) { mod!(game, "Combat") }
  let(:current) { version!(game, number: 1, status: RulebookVersion::STATUS_PUBLIC) }

  it "keeps existing feedback on the page when a session log is rejected" do
    sign_in carol
    logged = session!(carol, current, minutes: 40, scenarios: 2)
    feedback!(logged, combat, comments: "Still listed after a bad session.")

    expect do
      post "/rulebook_versions/#{current.id}/playtest_sessions", params: {
        playtest_session: { playtime_minutes: -1, scenarios_completed: 2 }
      }
    end.not_to change(PlaytestSession, :count)

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Playtime minutes must be greater than or equal to 0")
    expect(response.body).to include("value=\"-1\"")
    expect(response.body).to include("Still listed after a bad session.")
    expect(response.body).to include("Your feedback")
  end
end
