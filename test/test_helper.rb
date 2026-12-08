# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)
require "concierge_tickets"
require "minitest/autorun"
require "webmock/minitest"

BASE = "https://api.test"
EXT = "#{BASE}/api/v1/ext/g1"
MCP = "#{BASE}/api/v1/guilds/g1/mcp"
JSON_HEADERS = { "Content-Type" => "application/json" }.freeze
