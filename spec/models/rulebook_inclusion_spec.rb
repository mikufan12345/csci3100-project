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

  it "rejects a module when a public version is marked draft only in memory" do
    version = version!(game, number: 1, status: RulebookVersion::STATUS_PUBLIC)
    version.status = RulebookVersion::STATUS_DRAFT
    inclusion = described_class.new(rulebook_version: version, rule_module: mod!(game, "Combat"))

    expect(inclusion).not_to be_valid
    expect(inclusion.errors[:rulebook_version]).to include("modules are frozen once the version leaves draft")
    expect(version.reload.status).to eq(RulebookVersion::STATUS_PUBLIC)
  end

  it "rejects retargeting a module on a published version" do
    version = version!(game, number: 1, status: RulebookVersion::STATUS_DRAFT)
    combat = mod!(game, "Combat")
    magic = mod!(game, "Magic")
    inclusion = described_class.create!(rulebook_version: version, rule_module: combat)
    version.update!(status: RulebookVersion::STATUS_PUBLIC)

    expect(inclusion.update(rule_module: magic)).to be(false)
    expect(inclusion.errors[:rulebook_version]).to include("modules are frozen once the version leaves draft")
    expect(inclusion.reload.rule_module).to eq(combat)
  end

  it "rejects moving an inclusion onto a published version" do
    draft = version!(game, number: 1, status: RulebookVersion::STATUS_DRAFT)
    published = version!(game, number: 2, status: RulebookVersion::STATUS_PUBLIC)
    inclusion = described_class.create!(rulebook_version: draft, rule_module: mod!(game, "Combat"))

    expect(inclusion.update(rulebook_version: published)).to be(false)
    expect(inclusion.reload.rulebook_version).to eq(draft)
  end

  it "rejects moving an inclusion off a published version" do
    published = version!(game, number: 1, status: RulebookVersion::STATUS_DRAFT)
    draft = version!(game, number: 2, status: RulebookVersion::STATUS_DRAFT)
    combat = mod!(game, "Combat")
    inclusion = described_class.create!(rulebook_version: published, rule_module: combat)
    published.update!(status: RulebookVersion::STATUS_PUBLIC)

    expect(inclusion.update(rulebook_version: draft)).to be(false)
    expect(inclusion.reload.rulebook_version).to eq(published)
  end

  it "rejects a direct destroy once the version has left draft" do
    version = version!(game, number: 1, status: RulebookVersion::STATUS_DRAFT)
    inclusion = described_class.create!(rulebook_version: version, rule_module: mod!(game, "Combat"))
    version.update!(status: RulebookVersion::STATUS_PUBLIC)

    expect(inclusion.destroy).to be(false)
    expect(inclusion.errors[:rulebook_version]).to include("modules are frozen once the version leaves draft")
    expect(described_class.exists?(inclusion.id)).to be(true)
  end

  it "allows a direct destroy while the version is still a draft" do
    version = version!(game, number: 1, status: RulebookVersion::STATUS_DRAFT)
    inclusion = described_class.create!(rulebook_version: version, rule_module: mod!(game, "Combat"))

    expect(inclusion.destroy).to be_truthy
    expect(described_class.exists?(inclusion.id)).to be(false)
  end

  it "still removes inclusions when the published version itself is destroyed" do
    version = version!(game, number: 1, status: RulebookVersion::STATUS_DRAFT)
    described_class.create!(rulebook_version: version, rule_module: mod!(game, "Combat"))
    version.update!(status: RulebookVersion::STATUS_PUBLIC)

    expect(version.destroy).to be_truthy
    expect(described_class.where(rulebook_version_id: version.id)).to be_empty
  end
end
