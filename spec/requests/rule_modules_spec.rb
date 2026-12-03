# frozen_string_literal: true

require "rails_helper"

RSpec.describe "rule modules", type: :request do
  let(:neon) { studio!("Neon Dice Co.") }
  let(:alice) { member!(neon, User::STUDIO_ADMIN, "alice@example.com") }
  let(:carol) { member!(neon, User::PLAYTESTER, "carol@example.com") }
  let(:dave) { member!(neon, User::ARBITER, "dave@example.com") }
  let(:game) { game!(neon) }
  let!(:combat) { mod!(game, "Combat") }

  it "lets an admin create a module and returns to the game page" do
    sign_in alice

    expect do
      post game_project_rule_modules_path(game), params: { rule_module: { title: "Stealth" } }
    end.to change { game.rule_modules.order(:title).pluck(:title) }
      .from(["Combat"]).to(["Combat", "Stealth"])

    expect(response).to redirect_to(game_project_path(game))
  end

  it "lets an admin add a second module to the same game" do
    sign_in alice

    post game_project_rule_modules_path(game), params: { rule_module: { title: "Stealth" } }
    post game_project_rule_modules_path(game), params: { rule_module: { title: "Magic" } }

    expect(game.rule_modules.order(:title).pluck(:title)).to eq(["Combat", "Magic", "Stealth"])
  end

  it "redirects an unauthenticated visitor to sign in" do
    expect do
      post game_project_rule_modules_path(game), params: { rule_module: { title: "Stealth" } }
    end.not_to change(RuleModule, :count)

    expect(response).to redirect_to(new_user_session_path)
  end

  it "returns 403 when an arbiter adds a module" do
    sign_in dave

    expect do
      post game_project_rule_modules_path(game), params: { rule_module: { title: "Stealth" } }
    end.not_to change(RuleModule, :count)

    expect(response).to have_http_status(:forbidden)
  end

  it "shows the add-module form to an admin on the game page" do
    sign_in alice

    get game_project_path(game)

    expect(response.body).to include(%(action="#{game_project_rule_modules_path(game)}"))
  end

  it "hides the add-module form from a playtester on the game page" do
    sign_in carol

    get game_project_path(game)

    expect(response.body).not_to include(%(action="#{game_project_rule_modules_path(game)}"))
  end

  it "returns 403 when a playtester adds a module" do
    sign_in carol

    post game_project_rule_modules_path(game), params: { rule_module: { title: "Stealth" } }

    expect(response).to have_http_status(:forbidden)
    expect(game.rule_modules.where(title: "Stealth")).to be_empty
  end

  it "returns 404 when an admin adds a module to another studio's game" do
    foreign = game!(studio!("Dragon's Lair Designs"), "Lorebreakers")
    sign_in alice

    post game_project_rule_modules_path(foreign), params: { rule_module: { title: "Heist" } }

    expect(response).to have_http_status(:not_found)
  end

  it "returns 404 when the module is not on that game" do
    sign_in alice

    patch game_project_rule_module_path(game, 0), params: { rule_module: { title: "Missing" } }

    expect(response).to have_http_status(:not_found)
  end

  it "keeps the session, feedback, and saved modules when a new title is blank" do
    sign_in alice
    public_version = version!(game, number: 1, status: RulebookVersion::STATUS_PUBLIC)
    feedback!(session!(alice, public_version), combat, comments: "Keep this sentence.", severity: 2)

    post game_project_rule_modules_path(game), params: { rule_module: { title: "" } }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Title can&#39;t be blank")
    expect(response.body).to include("Keep this sentence.")
    expect(response.body).to include("Submit feedback")
    expect(response.body).to include('id="new_module_title"')
    expect(response.body).to include("Name for Combat")
    expect(response.body).not_to match(/Name for\s*</)
    expect(response.body).not_to include('value="Rename "')
    expect(game.rule_modules.order(:title).pluck(:title)).to eq(["Combat"])
  end

  it "shows a failed rename on that module and keeps the saved name" do
    sign_in alice

    patch game_project_rule_module_path(game, combat), params: { rule_module: { title: "" } }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Title can&#39;t be blank")
    expect(response.body).to include("Name for Combat")
    expect(response.body).to include(%(id="rename_module_#{combat.id}"))
    expect(response.body).to include('value=""')
    expect(combat.reload.title).to eq("Combat")
  end
end
