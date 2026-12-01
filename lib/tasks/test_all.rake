# frozen_string_literal

require "json"

namespace :test do
  desc "Run RSpec and Cucumber, then fail unless combined app/ coverage is at least 80%."
  task :all do
    rspec_ok = system("bundle exec rspec")
    cucumber_ok = system("bundle exec cucumber")
    abort("test:all failed") unless rspec_ok && cucumber_ok

    Rake::Task["test:coverage_check"].invoke
  end

  desc "Check that the recorded RSpec and Cucumber results cover at least 80% of app/."
  task :coverage_check do
    $LOAD_PATH.unshift(Rails.root.join("lib").to_s)
    require "coverage_gate"

    result = CoverageGate.new(
      resultset_path: Rails.root.join("coverage", ".resultset.json"),
      required_suites: ["RSpec", "Cucumber Features"]
    ).call
    puts result.message
    abort(result.message) unless result.passed?
  end
end
