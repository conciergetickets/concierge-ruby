# frozen_string_literal: true

require "json"
require "net/http"
require "openssl"
require "time"
require "uri"

require_relative "concierge_tickets/version"
require_relative "concierge_tickets/errors"
require_relative "concierge_tickets/http"
require_relative "concierge_tickets/resources"
require_relative "concierge_tickets/generated_tools"
require_relative "concierge_tickets/tools"
require_relative "concierge_tickets/client"
require_relative "concierge_tickets/webhook"

# Official Ruby SDK for Concierge (https://conciergetickets.net).
module ConciergeTickets
end
