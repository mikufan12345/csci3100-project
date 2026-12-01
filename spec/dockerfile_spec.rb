# frozen_string_literal

require "rails_helper"

RSpec.describe "Dockerfile" do
  let(:dockerfile) { Rails.root.join("Dockerfile").read }
  let(:locked_bundler_version) do
    lockfile = Rails.root.join("Gemfile.lock").read
    lockfile[/^BUNDLED WITH\s*\n\s*(\S+)/, 1]
  end

  it "installs the Bundler version required by Gemfile.lock" do
    expect(locked_bundler_version).to be_present
    expect(dockerfile).to include("gem install bundler -v #{locked_bundler_version}")
  end

  it "precompiles assets through Bundler" do
    expect(dockerfile).to include("bundle exec rails assets:precompile")
  end
end
