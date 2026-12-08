# frozen_string_literal: true

# Needs CONCIERGE_MCP_KEY and CONCIERGE_GUILD_ID.
require "concierge_tickets"

client = ConciergeTickets::Client.new
puts "#{client.tools.list.size} tools available"
p client.tools.list_tickets(status: "OPEN", limit: 5)
p client.tools.call("get_stats", { "from" => "2026-01-01" })
