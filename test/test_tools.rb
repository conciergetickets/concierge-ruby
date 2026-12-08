# frozen_string_literal: true

require_relative "test_helper"

class TestTools < Minitest::Test
  # Emulates the MCP endpoint. Returns the list of [message, session header] it received.
  def fake_server(expire_first_call: false, &results)
    seen = []
    sessions = 0
    expired = !expire_first_call
    stub_request(:post, MCP).to_return do |req|
      msg = JSON.parse(req.body)
      seen << [msg, req.headers["Mcp-Session-Id"]]
      if msg["method"] == "initialize"
        sessions += 1
        next { body: { jsonrpc: "2.0", id: msg["id"], result: {} }.to_json, headers: JSON_HEADERS.merge("Mcp-Session-Id" => "s#{sessions}") }
      end
      next { status: 202 } unless msg.key?("id")
      unless expired
        expired = true
        next { status: 404, body: '{"error":"Session not found"}', headers: JSON_HEADERS }
      end
      data = { jsonrpc: "2.0", id: msg["id"], result: results.call(msg) }.to_json
      { body: "event: message\ndata: #{data}\n\n", headers: { "Content-Type" => "text/event-stream" } }
    end
    seen
  end

  def text(obj) = { content: [{ type: "text", text: obj.is_a?(String) ? obj : obj.to_json }] }

  def setup
    @client = ConciergeTickets::Client.new(mcp_key: "mcp_k", guild_id: "g1", base_url: BASE)
  end

  def test_generated_method_maps_args_and_reuses_session
    seen = fake_server { |m| text(m["params"]) }
    out = @client.tools.add_tag(ticket_id: "t1", tag: "vip")
    assert_equal({ "name" => "add_tag", "arguments" => { "ticketId" => "t1", "tag" => "vip" } }, out)
    assert_equal %w[initialize notifications/initialized tools/call], seen.map { |m, _| m["method"] }
    assert_equal "s1", seen[2][1]
    @client.tools.query_audit_log(until: "2026-01-01")
    assert_equal({ "until" => "2026-01-01" }, seen.last[0]["params"]["arguments"])
    assert_equal 1, seen.count { |m, _| m["method"] == "initialize" }
  end

  def test_session_expiry_reinitializes_once
    seen = fake_server(expire_first_call: true) { text("plain") }
    assert_equal "plain", @client.tools.call("list_tags")
    assert_equal 2, seen.count { |m, _| m["method"] == "initialize" }
  end

  def test_list_paginates_and_tool_error_raises
    fake_server do |m|
      if m["method"] == "tools/list"
        m["params"]["cursor"] ? { tools: [{ name: "a" }] } : { tools: [{ name: "z" }], nextCursor: "c" }
      else
        { content: [{ type: "text", text: "bad ticket" }], isError: true }
      end
    end
    assert_equal %w[z a], @client.tools.list.map { |t| t["name"] }
    err = assert_raises(ConciergeTickets::ToolError) { @client.tools.close_ticket(ticket_id: "t1") }
    assert_equal "bad ticket", err.message
  end

  def test_auth_error
    stub_request(:post, MCP).to_return(status: 401, body: '{"error":"bad key"}', headers: JSON_HEADERS)
    assert_raises(ConciergeTickets::AuthenticationError) { @client.tools.list_tags }
  end

  def test_every_tool_generated_with_matching_params
    tools = JSON.parse(File.read(File.expand_path("../spec/tools.json", __dir__)))
    assert_equal 208, ConciergeTickets::GeneratedTools::TOOL_NAMES.size
    tools.each do |t|
      params = ConciergeTickets::Tools.instance_method(t["name"]).parameters
      assert_equal (t.dig("inputSchema", "properties") || {}).size, params.size, t["name"]
    end
  end
end
