# frozen_string_literal: true

require "rails_helper"

RSpec.describe "creating rule modules", type: :request do
  let(:studio) { studio!("Neon Dice Co.") }
  let(:foreign_studio) { studio!("Dragon's Lair Designs") }
  let(:admin) { member!(studio, User::STUDIO_ADMIN, "admin@example.com") }
  let(:arbiter) { member!(studio, User::ARBITER, "arbiter@example.com") }
  let(:playtester) { member!(studio, User::PLAYTESTER, "tester@example.com") }
  let(:game) { game!(studio, "Gloomhaven Remix") }
  let(:foreign_game) { game!(foreign_studio, "Lorebreakers") }

  def create_module(user, target_game, title)
    sign_in user
    post game_project_rule_modules_path(target_game), params: { rule_module: { title: title } }
  end

  it "creates a module on an admin's own game" do
    expect { create_module(admin, game, "Combat") }
      .to change { game.rule_modules.pluck(:title) }.from([]).to(["Combat"])
    expect(response).to redirect_to(game_project_path(game))
  end

  it "rejects a blank title with 422" do
    expect { create_module(admin, game, "") }
      .not_to change(RuleModule, :count)
    expect(response).to have_http_status(:unprocessable_entity)
    expect(CGI.unescapeHTML(response.body)).to include("Title can't be blank")
  end

  it "redirects an unauthenticated visitor to sign in" do
    expect {
      post game_project_rule_modules_path(game), params: { rule_module: { title: "Combat" } }
    }.not_to change(RuleModule, :count)
    expect(response).to redirect_to(new_user_session_path)
  end

  it "forbids a playtester" do
    expect { create_module(playtester, game, "Sneaky") }
      .not_to change(RuleModule, :count)
    expect(response).to have_http_status(:forbidden)
  end

  it "forbids an arbiter" do
    expect { create_module(arbiter, game, "Sneaky") }
      .not_to change(RuleModule, :count)
    expect(response).to have_http_status(:forbidden)
  end

  it "returns 404 for a foreign studio's game" do
    expect { create_module(admin, foreign_game, "Heist") }
      .not_to change(RuleModule, :count)
    expect(response).to have_http_status(:not_found)
  end

  it "offers an add-module form to an admin on the game page" do
    sign_in admin
    get game_project_path(game)

    expect(response.body).to include(%(action="#{game_project_rule_modules_path(game)}"))
  end

  it "does not offer an add-module form to a playtester" do
    sign_in playtester
    get game_project_path(game)

    expect(response.body).not_to include(%(action="#{game_project_rule_modules_path(game)}"))
  end

  it "can add a second module to the same game" do
    create_module(admin, game, "Combat")
    create_module(admin, game, "Magic")

    expect(game.rule_modules.order(:title).pluck(:title)).to eq(["Combat", "Magic"])
  end
end
