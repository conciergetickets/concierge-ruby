# frozen_string_literal: true

module ConciergeTickets
  # Verify webhooks sent by Concierge (X-Concierge-Signature = hex HMAC-SHA256 of the raw body).
  module Webhook
    SIGNATURE_HEADER = "X-Concierge-Signature"
    EVENT_HEADER = "X-Concierge-Event"

    module_function

    # true if the signature matches and (unless tolerance: nil) body.timestamp is within tolerance seconds.
    def verify(raw_body, signature, secret, tolerance: 300)
      construct_event(raw_body, signature, secret, tolerance: tolerance)
      true
    rescue WebhookVerificationError
      false
    end

    # Verifies and returns the parsed event Hash ("event", "timestamp", "data"); raises WebhookVerificationError.
    def construct_event(raw_body, signature, secret, tolerance: 300)
      raise WebhookVerificationError, "webhook secret is empty" if secret.nil? || secret.empty?

      expected = OpenSSL::HMAC.hexdigest("SHA256", secret, raw_body.to_s)
      given = signature.to_s.strip.downcase
      unless given.bytesize == expected.bytesize && OpenSSL.fixed_length_secure_compare(expected, given)
        raise WebhookVerificationError, "signature mismatch"
      end

      event = begin
        JSON.parse(raw_body.to_s)
      rescue JSON::ParserError
        raise WebhookVerificationError, "body is not valid JSON"
      end
      raise WebhookVerificationError, "body is not a JSON object" unless event.is_a?(Hash)

      # The signature covers no separate timestamp, so replay is limited via body.timestamp.
      if tolerance
        ts = begin
          Time.iso8601(event["timestamp"].to_s)
        rescue ArgumentError
          raise WebhookVerificationError, "missing or invalid timestamp"
        end
        raise WebhookVerificationError, "timestamp outside tolerance" if (Time.now - ts).abs > tolerance
      end
      event
    end
  end
end
