# frozen_string_literal: true

module ConciergeTickets
  # REST resources under /api/v1/ext/{guildId}. Responses are Hashes/Arrays with the API's camelCase keys.
  module Resources
    class Base
      def initialize(client)
        @client = client
      end

      private

      def req(method, path, query = nil, body = nil)
        @client.rest(method, path, query: query, body: body)
      end

      def esc(id) = URI.encode_www_form_component(id.to_s)
    end

    class Tickets < Base
      # One page: { "tickets" => [...], "total" => n }
      def list(status: nil, agent_id: nil, user_id: nil, limit: nil, offset: nil)
        req("GET", "/tickets", { status: status, agentId: agent_id, userId: user_id, limit: limit, offset: offset })
      end

      # Every matching ticket, paging by offset. Returns an Enumerator without a block.
      def each(status: nil, agent_id: nil, user_id: nil, page_size: 100, &block)
        return enum_for(:each, status: status, agent_id: agent_id, user_id: user_id, page_size: page_size) unless block

        offset = 0
        loop do
          page = list(status: status, agent_id: agent_id, user_id: user_id, limit: page_size, offset: offset)
          page["tickets"].each(&block)
          offset += page["tickets"].size
          break if page["tickets"].empty? || offset >= page["total"]
        end
      end

      def search(query, limit: nil) = req("GET", "/tickets/search", { q: query, limit: limit })
      def get(ticket_id) = req("GET", "/tickets/#{esc(ticket_id)}")
      # attributes: Hash matching the TicketUpdate schema, e.g. { priority: "HIGH" }
      def update(ticket_id, attributes) = req("PATCH", "/tickets/#{esc(ticket_id)}", nil, attributes)
    end

    class Agents < Base
      def list = req("GET", "/agents")
      def get(agent_id) = req("GET", "/agents/#{esc(agent_id)}")
    end

    class Customers < Base
      def list(q: nil, vip: nil, limit: nil) = req("GET", "/customers", { q: q, vip: vip, limit: limit })
      def get(user_id) = req("GET", "/customers/#{esc(user_id)}")
    end

    class Tags < Base
      def list = req("GET", "/tags")
    end

    class KnowledgeBase < Base
      def list = req("GET", "/kb")
      def create(attributes) = req("POST", "/kb", nil, attributes)
      def update(id, attributes) = req("PATCH", "/kb/#{esc(id)}", nil, attributes)
      def delete(id) = req("DELETE", "/kb/#{esc(id)}")
    end

    class Transcripts < Base
      def list(limit: nil) = req("GET", "/transcripts", { limit: limit })
      def get(ticket_id) = req("GET", "/transcripts/#{esc(ticket_id)}")
    end

    class Analytics < Base
      def summary(days: nil) = req("GET", "/analytics", { days: days })
      def peak_hours(days: nil) = req("GET", "/analytics/peak-hours", { days: days })
      # Returns parsed JSON, or the raw String for format: "csv".
      def export(days: nil, format: nil) = req("GET", "/analytics/export", { days: days, format: format })
    end

    class Csat < Base
      # { "average" => Float, "count" => Integer, "distribution" => { "5" => Integer, ... } }
      def summary = req("GET", "/csat")
      def responses(limit: nil, min_rating: nil) = req("GET", "/csat/responses", { limit: limit, minRating: min_rating })
    end

    # Dashboard routes with the account token (cpat_). Path relative to /api/v1, or to /api/v1/guilds/{id} via #guild.
    class Dashboard
      def initialize(client, prefix = "")
        @client = client
        @prefix = prefix
      end

      def request(method, path, body = nil, query: nil)
        @client.dashboard(method, "#{@prefix}/#{path.to_s.delete_prefix("/")}", query: query, body: body)
      end
    end

    class AccountTokens < Dashboard
      def list = request("GET", "/auth/tokens")
      # Returns { "id", "name", "token", "prefix", "createdAt" }; the token is shown only once.
      def create(name) = request("POST", "/auth/tokens", { name: name })
      def revoke(token_id) = request("DELETE", "/auth/tokens/#{URI.encode_www_form_component(token_id.to_s)}")
    end

    # client.account: acts as the dashboard user on every dashboard route.
    class Account < Dashboard
      attr_reader :tokens

      def initialize(client)
        super
        @tokens = AccountTokens.new(client)
      end

      def me = request("GET", "/auth/me")
      def guilds = request("GET", "/auth/guilds")
      # Guild-scoped requests; defaults to the client's guild_id.
      def guild(guild_id = nil)
        Dashboard.new(@client, "/guilds/#{guild_id ? URI.encode_www_form_component(guild_id.to_s) : @client.guild}")
      end
    end
  end
end
