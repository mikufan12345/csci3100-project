# frozen_string_literal

require "rails_helper"

RSpec.describe "draft creation", type: :request do
  let(:neon) { studio!("Neon Dice Co.") }
  let(:alice) { member!(neon, User::STUDIO_ADMIN, "alice@example.com") }
  let(:game) { game!(neon) }
  let!(:combat) { mod!(game, "Combat") }

  before do
    sign_in alice
  end

  it "shows the summary error when a blank draft is rejected" do
    expect do
      post "/game_projects/#{game.id}/rulebook_versions", params: {
        rulebook_version: { summary: "" },
        module_ids: [combat.id]
      }
    end.not_to change(RulebookVersion, :count)

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Summary can&#39;t be blank")
  end

  it "shows an error when no modules are selected" do
    expect do
      post "/game_projects/#{game.id}/rulebook_versions", params: {
        rulebook_version: { summary: "A draft with no modules." },
        module_ids: []
      }
    end.not_to change(RulebookVersion, :count)

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("select at least one module belonging to this game")
  end

  it "shows an error when only blank modules are selected" do
    expect do
      post "/game_projects/#{game.id}/rulebook_versions", params: {
        rulebook_version: { summary: "A draft with no modules." },
        module_ids: ["", ""]
      }
    end.not_to change(RulebookVersion, :count)

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("select at least one module belonging to this game")
  end

  it "rejects a foreign module id without creating a draft or inclusion" do
    other_game = game!(neon, "Quiet Dice")
    foreign_module = mod!(other_game, "Bidding")

    expect do
      post "/game_projects/#{game.id}/rulebook_versions", params: {
        rulebook_version: { summary: "A draft with a foreign module." },
        module_ids: [combat.id, foreign_module.id]
      }
    end.not_to change(RulebookInclusion, :count)

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("select at least one module belonging to this game")
    expect(RulebookVersion.where(game_project: game).count).to be_zero
  end

  it "rejects a non-numeric module id without creating a draft" do
    expect do
      post "/game_projects/#{game.id}/rulebook_versions", params: {
        rulebook_version: { summary: "A draft with a bad module id." },
        module_ids: ["abc"]
      }
    end.not_to change(RulebookVersion, :count)

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("select at least one module belonging to this game")
  end

  it "creates one inclusion for duplicate module ids" do
    expect do
      post "/game_projects/#{game.id}/rulebook_versions", params: {
        rulebook_version: { summary: "A valid draft." },
        module_ids: [combat.id, combat.id.to_s]
      }
    end.to change(RulebookInclusion, :count).by(1)

    expect(response).to have_http_status(:redirect)
    draft = RulebookVersion.where(game_project: game).last
    expect(draft.rulebook_inclusions.count).to eq(1)
  end

  it "creates inclusions for valid module ids" do
    magic = mod!(game, "Magic")

    expect do
      post "/game_projects/#{game.id}/rulebook_versions", params: {
        rulebook_version: { summary: "A valid draft." },
        module_ids: [combat.id, magic.id]
      }
    end.to change(RulebookInclusion, :count).by(2)

    expect(response).to have_http_status(:redirect)
    draft = RulebookVersion.where(game_project: game).last
    expect(draft.rulebook_inclusions.count).to eq(2)
  end

  it "keeps the session and own feedback when a blank draft is rejected" do
    public_version = version!(game, number: 1, status: RulebookVersion::STATUS_PUBLIC)
    logged = session!(alice, public_version)
    feedback!(logged, combat, comments: "Still visible after the failed save.", severity: 1)

    post "/game_projects/#{game.id}/rulebook_versions", params: {
      rulebook_version: { summary: "" },
      module_ids: [combat.id]
    }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Summary can&#39;t be blank")
    expect(response.body).to include("Submit feedback")
    expect(response.body).to include("Still visible after the failed save.")
  end

  it "does not archive the public version when a draft save fails" do
    public_version = version!(game, number: 1, status: RulebookVersion::STATUS_PUBLIC)

    post "/game_projects/#{game.id}/rulebook_versions", params: {
      rulebook_version: { summary: "" },
      module_ids: [combat.id]
    }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(public_version.reload.status).to eq(RulebookVersion::STATUS_PUBLIC)
  end

  it "returns the draft form when a concurrent save takes the version number" do
    allow_any_instance_of(RulebookVersion).to receive(:save!).and_raise(ActiveRecord::RecordNotUnique)

    expect do
      post "/game_projects/#{game.id}/rulebook_versions", params: {
        rulebook_version: { summary: "A raced draft." },
        module_ids: [combat.id]
      }
    end.not_to change(RulebookVersion, :count)

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("that version number was just saved")
    expect(response.body).to include("Save draft")
  end

  it "returns 422 when publish replacements are not a map" do
    draft = version!(game, number: 1, status: RulebookVersion::STATUS_DRAFT)

    post "/rulebook_versions/#{draft.id}/publish", params: { replacements: "foo" }

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("module ids must be positive integers")
    expect(draft.reload.status).to eq(RulebookVersion::STATUS_DRAFT)
  end

  it "returns the service failure message when the version is not a draft" do
    public_version = version!(game, number: 1, status: RulebookVersion::STATUS_PUBLIC)

    post "/rulebook_versions/#{public_version.id}/publish"

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("only a draft version can be published")
    expect(public_version.reload.status).to eq(RulebookVersion::STATUS_PUBLIC)
  end
end
