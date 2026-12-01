# frozen_string_literal

# Shared SimpleCov bootstrap for every suite. Start it before Rails loads so
# application files are tracked as they are required. Coverage can be disabled
# explicitly for non-test invocations such as Cucumber dry runs:
#
#   COVERAGE=0 bundle exec cucumber -p dryrun
require "simplecov"

unless ENV["COVERAGE"] == "0"
  SimpleCov.merge_timeout = 86_400
  SimpleCov.start do
    project_name ENV.fetch("SIMPLECOV_PROJECT_NAME", "Rails")
    skip "/config/"
    skip "/test/"
    skip "/spec/"
    skip "/lib/"
    skip "/features/"
    skip "/vendor/"
  end
end
