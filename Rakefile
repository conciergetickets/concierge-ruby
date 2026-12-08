# frozen_string_literal: true

require "rake/testtask"

Rake::TestTask.new(:test) { |t| t.pattern = "test/test_*.rb" }

desc "Regenerate lib/concierge_tickets/generated_tools.rb from spec/tools.json"
task(:generate) { ruby "script/generate_tools.rb" }

task default: :test
