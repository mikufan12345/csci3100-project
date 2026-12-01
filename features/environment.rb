# Cucumber environment hook. cucumber-rails loads the Rails app after this
# file runs, so SimpleCov starts here: it tracks the application files as
# they load, which the support files could not do.

ENV["RAILS_ENV"] ||= "test"
ENV["SIMPLECOV_PROJECT_NAME"] ||= "Cucumber Features"
require_relative "../lib/simplecov_setup"