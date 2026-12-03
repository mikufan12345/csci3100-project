# frozen_string_literal: true

require "rails_helper"

RSpec.describe RulebookInclusion, type: :model do
  let(:studio) { studio!("Neon Dice Co.") }
  let(:game) { game!(studio) }

  it "accepts a module and version from the same game" do
    inclusion = described_class.new(
      rulebook_version: version!(game, number: 1, status: RulebookVersion::STATUS_DRAFT),
      rule_module: mod!(game, "Combat")
    )
    expect(inclusion).to be_valid
    expect(inclusion.save).to be(true)
  end

  it "rejects a module from another game" do
    other_game = game!(studio, "Quiet Dice")
    inclusion = described_class.new(
      rulebook_version: version!(game, number: 1, status: RulebookVersion::STATUS_DRAFT),
      rule_module: mod!(other_game, "Bidding")
    )
    expect(inclusion).not_to be_valid
    expect(inclusion.errors[:rule_module]).to include("must belong to the version's game")
  end

  it "rejects a module added after the version leaves draft" do
    inclusion = described_class.new(
      rulebook_version: version!(game, number: 1, status: RulebookVersion::STATUS_PUBLIC),
      rule_module: mod!(game, "Combat")
    )
    expect(inclusion).not_to be_valid
    expect(inclusion.errors[:rulebook_version]).to include("modules are frozen once the version leaves draft")
  end
end
