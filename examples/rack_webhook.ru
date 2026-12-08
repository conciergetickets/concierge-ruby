# frozen_string_literal: true

# rackup examples/rack_webhook.ru  (needs CONCIERGE_WEBHOOK_SECRET)
require "concierge_tickets"

SECRET = ENV.fetch("CONCIERGE_WEBHOOK_SECRET")

run lambda { |env|
  req = Rack::Request.new(env)
  return [404, {}, []] unless req.post? && req.path == "/webhooks/concierge"

  begin
    event = ConciergeTickets::Webhook.construct_event(req.body.read, env["HTTP_X_CONCIERGE_SIGNATURE"], SECRET)
  rescue ConciergeTickets::WebhookVerificationError
    return [400, { "content-type" => "text/plain" }, ["invalid signature"]]
  end
  puts "#{event['event']}: #{event['data']}"
  [200, { "content-type" => "application/json" }, ['{"ok":true}']]
}
