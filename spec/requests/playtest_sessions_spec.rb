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

  it "states the feedback gate and hides the comment box when the latest session is short" do
    sign_in carol
    session!(carol, current, minutes: 29, scenarios: 1)

    get game_project_path(game)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Feedback needs at least 30 minutes and 2 scenarios.")
    expect(response.body).to include("This session is 29 minutes and 1 scenario.")
    expect(response.body).to include("Playtime must be at least 30 minutes.")
    expect(response.body).to include("At least 2 scenarios must be completed.")
    expect(response.body).not_to include("Submit feedback")
  end

  it "opens the comment box once the latest session meets the gate" do
    sign_in carol
    session!(carol, current, minutes: 30, scenarios: 2)

    get game_project_path(game)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Feedback needs at least 30 minutes and 2 scenarios.")
    expect(response.body).to include("Submit feedback")
    expect(response.body).not_to include("Playtime must be at least 30 minutes.")
    expect(response.body).not_to include("At least 2 scenarios must be completed.")
  end
end
