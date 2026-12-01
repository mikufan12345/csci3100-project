ENV["RAILS_ENV"] ||= "test"
# SimpleCov must start before Rails so CI's eager-loaded app/ files are tracked.
ENV["SIMPLECOV_PROJECT_NAME"] ||= "Minitest"
require_relative "../lib/simplecov_setup"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Add more helper methods to be used by all tests here...
  end
end
