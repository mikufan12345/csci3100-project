# frozen_string_literal

require "rails_helper"

RSpec.describe "CI workflow" do
  let(:workflow) { Rails.root.join(".github", "workflows", "ci.yml").read }

  it "enforces RSpec, Cucumber, and the coverage gate without continue-on-error" do
    expect(workflow).to include("run: bin/rspec")
    expect(workflow).to include("run: bundle exec cucumber")
    expect(workflow).to include("run: bundle exec rake test:coverage_check")
    expect(workflow).not_to include("continue-on-error")
  end

  it "uses the Rails binstub that works under bundler-cache" do
    expect(workflow).to include("run: bundle exec rails db:prepare")
    expect(workflow).not_to include("run: bin/rails db:prepare")
  end

  it "does not eager-load non-class setup files from lib" do
    application = Rails.root.join("config", "application.rb").read
    expect(application).to include('config.autoload_lib(ignore: %w(assets tasks simplecov_setup.rb coverage_gate.rb))')
  end
end
