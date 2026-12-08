# frozen_string_literal: true

require "rails_helper"

RSpec.describe RuleModule, type: :model do
  let(:studio) { studio!("Neon Dice Co.") }
  let(:game) { game!(studio) }

  it "accepts a replacement from the same game" do
    combat = mod!(game, "Combat")
    magic = mod!(game, "Magic")
    combat.update!(replaced_by: magic)
    expect(combat.reload.replaced_by).to eq(magic)
  end

  it "rejects a replacement from another game" do
    combat = mod!(game, "Combat")
    foreign = mod!(game!(studio!("Dragon's Lair Designs"), "Lorebreakers"), "Heist")
    combat.replaced_by = foreign
    expect(combat).not_to be_valid
    expect(combat.errors[:replaced_by]).to include("must be another module of this game")
  end

  it "rejects self-replacement" do
    combat = mod!(game, "Combat")
    combat.replaced_by = combat
    expect(combat).not_to be_valid
    expect(combat.errors[:replaced_by]).to include("must be another module of this game")
  end

  it "destroys its escalations with the module" do
    combat = mod!(game, "Combat")
    escalation = Escalation.create!(rule_module: combat, severity: Feedback::SEVERITY_HIGH)
    expect(Escalation.where(rule_module_id: combat.id).count).to eq(1)

    combat.destroy!
    expect(Escalation.where(rule_module_id: escalation.rule_module_id).count).to eq(0)
  end

  it "allows no replacement" do
    expect(mod!(game, "Combat")).to be_valid
  end

  it "requires a title" do
    expect(RuleModule.new(game_project: game, title: "  ")).not_to be_valid
  end
end
