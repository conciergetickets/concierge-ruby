# frozen_string_literal: true

module ConciergeTickets
  # Net::HTTP wrapper with retries (429 always; 5xx/network only for idempotent requests).
  class HTTP
    IDEMPOTENT = %w[GET HEAD PUT PATCH DELETE].freeze
    ERRORS = { 401 => AuthenticationError, 403 => PermissionError, 404 => NotFoundError, 429 => RateLimitError }.freeze
    NETWORK_ERRORS = [IOError, SystemCallError, SocketError, Timeout::Error, OpenSSL::SSL::SSLError].freeze

    Response = Struct.new(:status, :headers, :body) do
      def json?
        headers["content-type"].to_s.include?("json")
      end

      def data
        json? && !body.to_s.empty? ? JSON.parse(body) : body
      rescue JSON::ParserError
        body
      end
    end

    def initialize(timeout:, max_retries:, sleeper: ->(s) { sleep(s) })
      @timeout = timeout
      @max_retries = max_retries
      @sleeper = sleeper
    end

    # Returns a Response; does not raise on HTTP error statuses (see #raise_for).
    def request(method, url, headers:, body: nil, idempotent: nil)
      uri = URI(url)
      safe = idempotent.nil? ? IDEMPOTENT.include?(method) : idempotent
      attempt = 0
      loop do
        begin
          res = perform(method, uri, headers, body)
        rescue *NETWORK_ERRORS => e
          raise APIError, "request failed: #{e.message}" if attempt >= @max_retries || !safe

          res = nil
        end
        return res if res && (attempt >= @max_retries || !(res.status == 429 || (safe && res.status >= 500)))

        @sleeper.call(delay(attempt, res))
        attempt += 1
      end
    end

    def self.raise_for(res)
      return if res.status < 400

      data = res.data
      msg = (data.is_a?(Hash) && data["error"]) || (res.body.to_s.empty? ? "HTTP #{res.status}" : res.body.to_s)
      code = data.is_a?(Hash) ? data["code"] : nil
      klass = ERRORS.fetch(res.status, APIError)
      if klass == RateLimitError
        ra = res.headers["retry-after"]
        raise klass.new(msg, status: res.status, code: code, body: data, retry_after: ra && Float(ra, exception: false))
      end
      raise klass.new(msg, status: res.status, code: code, body: data)
    end

    private

    def perform(method, uri, headers, body)
      req = Net::HTTPGenericRequest.new(method, !body.nil?, true, uri.request_uri, headers)
      req.body = body if body
      res = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                                                open_timeout: @timeout, read_timeout: @timeout, write_timeout: @timeout) do |http|
        http.request(req)
      end
      Response.new(res.code.to_i, res.each_header.to_h, res.body)
    end

    def delay(attempt, res)
      ra = res && Float(res.headers["retry-after"].to_s, exception: false)
      ra ? [ra, 0].max : [0.5 * (2**attempt), 8.0].min
    end
  end
end
