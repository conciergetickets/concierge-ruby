# frozen_string_literal: true

# config/routes.rb:  post "/webhooks/concierge", to: "concierge_webhooks#create"
class ConciergeWebhooksController < ActionController::API
  def create
    event = ConciergeTickets::Webhook.construct_event(
      request.raw_post, # the RAW body: re-serialised params will not match the signature
      request.headers[ConciergeTickets::Webhook::SIGNATURE_HEADER],
      ENV.fetch("CONCIERGE_WEBHOOK_SECRET")
    )
    case event["event"]
    when "ticket_created" then Rails.logger.info("new ticket #{event['data']}")
    end
    head :ok
  rescue ConciergeTickets::WebhookVerificationError
    head :bad_request
  end
end
