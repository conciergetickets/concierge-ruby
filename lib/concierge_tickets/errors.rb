# frozen_string_literal: true

module ConciergeTickets
  # Base class for every error raised by this gem.
  class Error < StandardError; end

  # The API returned an error response, or the request could not complete.
  class APIError < Error
    attr_reader :status, :code, :body

    def initialize(message = nil, status: nil, code: nil, body: nil)
      super(message)
      @status = status
      @code = code
      @body = body
    end
  end

  class AuthenticationError < APIError; end # 401
  class PermissionError < APIError; end # 403
  class NotFoundError < APIError; end # 404

  # 429 after all retries were used.
  class RateLimitError < APIError
    attr_reader :retry_after

    def initialize(message = nil, retry_after: nil, **kwargs)
      super(message, **kwargs)
      @retry_after = retry_after
    end
  end

  # A tool call returned isError: true, or a JSON-RPC error.
  class ToolError < APIError; end

  # Webhook signature or timestamp check failed.
  class WebhookVerificationError < Error; end
end
