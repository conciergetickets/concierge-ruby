# frozen_string_literal: true

module ConciergeTickets
  # The tools API (MCP over Streamable HTTP): client.tools.<name>(**kwargs), #call, #list.
  class Tools
    include GeneratedTools

    PROTOCOL_VERSION = "2024-11-05"

    def initialize(client)
      @client = client
      @session = nil
      @id = 0
      @mutex = Mutex.new
    end

    # Call any tool by name with API-shaped (camelCase) arguments. JSON text results are parsed.
    def call(name, arguments = {})
      result = rpc("tools/call", { name: name, arguments: arguments || {} })
      text = Array(result && result["content"]).select { |c| c["type"] == "text" }.map { |c| c["text"] }.join("\n")
      raise ToolError.new(text.empty? ? "tool returned an error" : text, body: result) if result && result["isError"]
      return result if text.empty?

      begin
        JSON.parse(text)
      rescue JSON::ParserError
        text
      end
    end

    # The tool catalog: [{ "name", "description", "inputSchema" }, ...]
    def list
      tools = []
      cursor = nil
      loop do
        res = rpc("tools/list", cursor ? { cursor: cursor } : {}, idempotent: true) || {}
        tools.concat(res["tools"] || [])
        cursor = res["nextCursor"]
        return tools unless cursor
      end
    end

    private

    def rpc(method, params, idempotent: false)
      @mutex.synchronize { initialize_session unless @session }
      res, id = post(method, params, idempotent: idempotent)
      if [400, 404].include?(res.status) && res.body.to_s.downcase.include?("session")
        @mutex.synchronize { initialize_session }
        res, id = post(method, params, idempotent: idempotent)
      end
      HTTP.raise_for(res)
      unwrap(message(res, id))
    end

    def initialize_session
      @session = nil
      res, id = post("initialize", { protocolVersion: PROTOCOL_VERSION, capabilities: {},
                                     clientInfo: { name: "concierge-ruby", version: VERSION } }, idempotent: true)
      HTTP.raise_for(res)
      unwrap(message(res, id))
      @session = res.headers["mcp-session-id"]
      HTTP.raise_for(post("notifications/initialized", {}, notify: true, idempotent: true).first)
    end

    def post(method, params, notify: false, idempotent: false)
      id = @mutex.owned? ? (@id += 1) : @mutex.synchronize { @id += 1 }
      payload = { jsonrpc: "2.0", method: method, params: params }
      payload[:id] = id unless notify
      [@client.mcp_post(JSON.generate(payload), @session, idempotent: idempotent), id]
    end

    def message(res, id)
      return JSON.parse(res.body) unless res.headers["content-type"].to_s.include?("text/event-stream")

      res.body.to_s.each_line do |line|
        next unless line.start_with?("data:")

        msg = JSON.parse(line.delete_prefix("data:").strip) rescue next
        return msg if msg.is_a?(Hash) && msg["id"] == id
      end
      raise APIError.new("no JSON-RPC response in event stream", status: res.status, body: res.body)
    end

    def unwrap(msg)
      if msg["error"]
        err = msg["error"]
        raise ToolError.new(err["message"] || "JSON-RPC error", code: err["code"]&.to_s, body: msg)
      end
      msg["result"]
    end
  end
end
