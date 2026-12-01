# frozen_string_literal

require "rails_helper"

RSpec.describe "shared SimpleCov setup" do
  let(:setup) { Rails.root.join("lib", "simplecov_setup.rb").read }

  it "uses SimpleCov.skip rather than the deprecated add_filter" do
    expect(setup).to include("skip ")
    expect(setup).not_to include("add_filter")
  end

  it "is required by RSpec, Cucumber, and Minitest before Rails loads" do
    {
      Rails.root.join("spec", "rails_helper.rb") => "config/environment",
      Rails.root.join("test", "test_helper.rb") => "config/environment"
    }.each do |path, rails_require|
      content = path.read
      setup_index = content.index('require_relative "../lib/simplecov_setup"')
      expect(setup_index).not_to be_nil
      expect(setup_index).to be < content.index(rails_require)
    end

    expect(Rails.root.join("features", "environment.rb").read).to include('require_relative "../lib/simplecov_setup"')
  end

  it "can skip coverage explicitly for dry runs" do
    expect(setup).to include('ENV["COVERAGE"]')
    expect(setup).to include("unless ENV")
  end
end
