# frozen_string_literal

require "rails_helper"

RSpec.describe "feedback list and visibility", type: :request do
  let(:neon) { studio!("Neon Dice Co.") }
  let(:dragon) { studio!("Dragon's Lair Designs") }
  let(:alice) { member!(neon, User::STUDIO_ADMIN, "alice@example.com") }
  let(:carol) { member!(neon, User::PLAYTESTER, "carol@example.com") }
  let(:frank) { member!(neon, User::PLAYTESTER, "frank@example.com") }
  let(:dave) { member!(neon, User::ARBITER, "dave@example.com") }
  let(:erin) { member!(dragon, User::PLAYTESTER, "erin@example.com") }
  let(:game) { game!(neon) }
  let(:combat) { mod!(game, "Combat") }
  let(:current) { version!(game, number: 1, status: 1) }
  let(:carol_note) { feedback!(session!(carol, current), combat, comments: "Carol sees the deck.") }
  let(:carol_bug) do
    feedback!(session!(carol, current), combat, comments: "Carol found a bug.", status: 1)
  end
  let(:frank_note) { feedback!(session!(frank, current), combat, comments: "Frank keeps the coin.") }

  it "renders readable labels in the filter dropdowns" do
    game
    game!(dragon, "Lorebreakers")
    sign_in dave
    get "/feedbacks"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("<option value=\"unreviewed\"")
    expect(response.body).to match(/<option value="unreviewed"[^>]*>unreviewed<\/option>/)
    expect(response.body).to match(/<option value="working_as_intended"[^>]*>working_as_intended<\/option>/)
    expect(response.body).to match(/<option value="re_evaluation"[^>]*>re_evaluation<\/option>/)
    expect(response.body).to match(/<option value="medium"[^>]*>medium<\/option>/)
    expect(response.body).to match(/<option value="escalated"[^>]*>escalated<\/option>/)
    expect(response.body).to match(/<option value="#{game.id}"[^>]*>#{game.title}<\/option>/)
    expect(response.body).not_to include("%= name %>")
    expect(response.body).not_to include("%= game.title %>")
  end

  it "returns 404 for a foreign game filter" do
    foreign_game = game!(dragon, "Lorebreakers")
    sign_in dave
    get "/feedbacks", params: { game_project_id: foreign_game.id }
    expect(response).to have_http_status(:not_found)
  end

  it "returns 404 for a missing game filter" do
    sign_in dave
    get "/feedbacks", params: { game_project_id: 999_999 }
    expect(response).to have_http_status(:not_found)
  end

  it "filters by one of the studio's games and rejects a non-numeric id" do
    other_game = game!(neon, "Quiet Dice")
    carol_note
    sign_in dave
    get "/feedbacks", params: { game_project_id: other_game.id }
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include("Carol sees the deck.")

    get "/feedbacks", params: { game_project_id: "abc" }
    expect(response).to have_http_status(:not_found)
  end

  it "defaults the triage list to the studio's unreviewed feedback" do
    carol_note
    carol_bug
    sign_in dave
    get "/feedbacks"
    expect(response.body).to include("Carol sees the deck.")
    expect(response.body).not_to include("Carol found a bug.")
  end

  it "lists every status when asked for all" do
    carol_note
    carol_bug
    sign_in dave
    get "/feedbacks?status=all"
    expect(response.body).to include("Carol found a bug.")
    expect(response.body).to include("Carol sees the deck.")
  end

  it "rejects an unknown status" do
    sign_in dave
    get "/feedbacks?status=settled"
    expect(response).to have_http_status(:unprocessable_entity)
  end

  it "lets a playtester read their own row" do
    sign_in carol
    get "/feedbacks/#{carol_note.id}"
    expect(response).to have_http_status(:ok)
  end

  it "returns 404 when a playtester reads another playtester's row" do
    sign_in carol
    get "/feedbacks/#{frank_note.id}"
    expect(response).to have_http_status(:not_found)
  end

  it "keeps earlier feedback on the page when a new note is rejected" do
    sign_in carol
    logged = session!(carol, current, minutes: 40, scenarios: 2)
    feedback!(logged, combat, comments: "Keep this note on the page.")

    post "/playtest_sessions/#{logged.id}/feedbacks", params: {
      feedback: { rule_module_id: combat.id, severity: 2, comments: "" }
    }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Comments can&#39;t be blank")
    expect(response.body).to include("Keep this note on the page.")
    expect(response.body).to include("Your feedback")
  end

  it "shows the rejected note's errors when the game has no public version" do
    version = version!(game, number: 7, status: 1)
    include_module!(version, combat)
    logged = session!(carol, version, minutes: 40, scenarios: 2)
    # Publish history: the session outlived its version, and no newer
    # version has been published, so the game has no public version now.
    version.update_columns(status: RulebookVersion::STATUS_ARCHIVED)
    sign_in carol

    post "/playtest_sessions/#{logged.id}/feedbacks", params: {
      feedback: { rule_module_id: combat.id, severity: 2, comments: "" }
    }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Comments can&#39;t be blank")
  end

  it "lists the session's own version modules in the rejected note form" do
    older = version!(game, number: 7, status: 1)
    magic = mod!(game, "Magic")
    include_module!(older, combat)
    include_module!(older, magic)
    logged = session!(carol, older, minutes: 40, scenarios: 2)
    # Publish history: the session's version was archived when v8 went
    # public, so only v8's modules are on the page by default.
    older.update_columns(status: RulebookVersion::STATUS_ARCHIVED)
    public_now = version!(game, number: 8, status: 1)
    include_module!(public_now, combat)
    sign_in carol

    post "/playtest_sessions/#{logged.id}/feedbacks", params: {
      feedback: { rule_module_id: combat.id, severity: 2, comments: "" }
    }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Comments can&#39;t be blank")
    expect(response.body).to match(/<option[^>]*>Magic<\/option>/)
  end

  it "shows the verdict and severity beside each of the playtester's notes" do
    logged = session!(carol, current, minutes: 40, scenarios: 2)
    notes = [
      ["Still open.", 0, 2, "unreviewed", "high"],
      ["Confirmed break.", 1, 1, "valid_bug", "medium"],
      ["Rules allow it.", 2, 0, "working_as_intended", "low"],
      ["Needs another look.", 3, 2, "re_evaluation", "high"]
    ]
    notes.each do |comments, status, severity, _status_name, _severity_name|
      feedback!(logged, combat, comments: comments, status: status, severity: severity)
    end

    sign_in carol
    get game_project_path(game)

    expect(response).to have_http_status(:ok)
    notes.each do |comments, _status, _severity, status_name, severity_name|
      note = Feedback.find_by!(comments: comments)
      expect(response.body).to include(%(<a href="/feedbacks/#{note.id}">#{comments}</a>))
      expect(response.body).to match(
        %r{<a href="/feedbacks/#{note.id}">#{Regexp.escape(comments)}</a>\s*<span class="feedback-marks">\s*<span class="pill pill-#{status_name}">#{status_name}</span>\s*<span class="pill pill-#{severity_name}">#{severity_name}</span>}
      )
    end
  end

  it "returns 404 when a playtester gives feedback on a foreign studio's session" do
    foreign_game = game!(dragon, "Lorebreakers")
    foreign_version = version!(foreign_game, number: 1, status: 1)
    foreign_session = session!(erin, foreign_version, minutes: 40, scenarios: 2)
    sign_in carol
    post "/feedbacks", params: {
      playtest_session_id: foreign_session.id,
      feedback: { rule_module_id: combat.id, severity: "low", comments: "Not my session." }
    }
    expect(response).to have_http_status(:not_found)
    expect(Feedback.where(comments: "Not my session.").count).to be_zero
  end
end