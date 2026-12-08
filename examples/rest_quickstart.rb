# frozen_string_literal: true

# Needs CONCIERGE_API_KEY and CONCIERGE_GUILD_ID.
require "concierge_tickets"

client = ConciergeTickets::Client.new
client.tickets.each(status: "OPEN").first(10).each { |t| puts "##{t['number']} #{t['username']} #{t['status']}" }
hit = client.tickets.search("refund", limit: 1).first
client.tickets.update(hit["id"], { priority: "HIGH" }) if hit
p client.analytics.summary(days: 7)
