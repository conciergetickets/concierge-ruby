# frozen_string_literal: true

module ConciergeTickets
  # Concierge API client. REST resources use api_key; #tools uses mcp_key.
  #
  #   client = ConciergeTickets::Client.new(api_key: "conc_...", guild_id: "123")
  #   client.tickets.list(status: "OPEN")
  class Client
    DEFAULT_BASE_URL = "https://api.conciergetickets.net"
    USER_AGENT = "concierge-ruby/#{VERSION}".freeze

    attr_reader :api_key, :mcp_key, :guild_id, :base_url, :timeout, :max_retries,
                :tickets, :agents, :customers, :tags, :kb, :transcripts, :analytics, :csat, :tools

    def initialize(api_key: nil, mcp_key: nil, guild_id: nil, base_url: nil, timeout: 30, max_retries: 2,
                   sleeper: ->(s) { sleep(s) })
      @api_key = api_key || ENV["CONCIERGE_API_KEY"]
      @mcp_key = mcp_key || ENV["CONCIERGE_MCP_KEY"]
      @guild_id = guild_id || ENV["CONCIERGE_GUILD_ID"]
      @base_url = (base_url || ENV["CONCIERGE_BASE_URL"] || DEFAULT_BASE_URL).chomp("/")
      @timeout = timeout
      @max_retries = max_retries
      @http = HTTP.new(timeout: timeout, max_retries: max_retries, sleeper: sleeper)
      @tickets = Resources::Tickets.new(self)
      @agents = Resources::Agents.new(self)
      @customers = Resources::Customers.new(self)
      @tags = Resources::Tags.new(self)
      @kb = Resources::KnowledgeBase.new(self)
      @transcripts = Resources::Transcripts.new(self)
      @analytics = Resources::Analytics.new(self)
      @csat = Resources::Csat.new(self)
      @tools = Tools.new(self)
    end

    # @api private
    def rest(method, path, query: nil, body: nil)
      raise Error, "api_key is required (pass api_key: or set CONCIERGE_API_KEY)" unless api_key

      url = "#{base_url}/api/v1/ext/#{guild}#{path}"
      query = query&.compact
      url += "?#{URI.encode_www_form(query)}" if query && !query.empty?
      headers = { "Authorization" => "Bearer #{api_key}", "User-Agent" => USER_AGENT, "Accept" => "application/json" }
      headers["Content-Type"] = "application/json" if body
      res = @http.request(method, url, headers: headers, body: body && JSON.generate(body))
      HTTP.raise_for(res)
      res.status == 204 ? nil : res.data
    end

    # @api private
    def mcp_post(json, session, idempotent:)
      raise Error, "mcp_key is required for tools (pass mcp_key: or set CONCIERGE_MCP_KEY)" unless mcp_key

      headers = { "Authorization" => "Bearer #{mcp_key}", "User-Agent" => USER_AGENT,
                  "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream" }
      headers["mcp-session-id"] = session if session
      @http.request("POST", "#{base_url}/api/v1/guilds/#{guild}/mcp", headers: headers, body: json, idempotent: idempotent)
    end

    private

    def guild
      raise Error, "guild_id is required (pass guild_id: or set CONCIERGE_GUILD_ID)" unless guild_id

      URI.encode_www_form_component(guild_id)
    end
  end
end
