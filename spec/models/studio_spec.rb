# frozen_string_literal: true

require "rails_helper"

RSpec.describe Studio, type: :model do
  it "requires a name" do
    expect(Studio.new(name: "  ")).not_to be_valid
  end

  it "rejects a second studio whose name differs only by case" do
    Studio.create!(name: "Neon Dice Co.")
    duplicate = Studio.new(name: "neon dice co.")
    expect(duplicate).not_to be_valid
    expect {
      ActiveRecord::Base.connection.execute(
        "INSERT INTO studios (name, created_at, updated_at) VALUES ('NEON DICE CO.', NOW(), NOW())"
      )
    }.to raise_error(ActiveRecord::StatementInvalid)
  end
end
