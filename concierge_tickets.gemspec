# frozen_string_literal: true

require_relative "lib/concierge_tickets/version"

Gem::Specification.new do |s|
  s.name = "concierge_tickets"
  s.version = ConciergeTickets::VERSION
  s.summary = "Official Ruby SDK for Concierge: Discord-native customer support"
  s.description = "REST API client, all 208 Concierge tools, and webhook signature verification. Stdlib only."
  s.authors = ["Concierge"]
  s.email = ["security@conciergetickets.net"]
  s.homepage = "https://conciergetickets.net"
  s.license = "MIT"
  s.required_ruby_version = ">= 3.0"
  s.files = Dir["lib/**/*.rb", "README.md", "LICENSE", "CHANGELOG.md"]
  s.metadata = { "source_code_uri" => "https://github.com/conciergetickets/concierge-ruby",
                 "changelog_uri" => "https://github.com/conciergetickets/concierge-ruby/blob/main/CHANGELOG.md",
                 "rubygems_mfa_required" => "true" }
end
