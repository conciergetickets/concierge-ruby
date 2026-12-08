# frozen_string_literal: true

require_relative "test_helper"

class TestAccount < Minitest::Test
  def setup
    @c = ConciergeTickets::Client.new(account_token: "cpat_x", base_url: BASE, sleeper: ->(_) {})
  end

  def test_dashboard_routes_use_account_token
    auth = { "Authorization" => "Bearer cpat_x" }
    me = stub_request(:get, "#{BASE}/api/v1/auth/me").with(headers: auth).to_return(body: '{"id":"u"}', headers: JSON_HEADERS)
    stub_request(:post, "#{BASE}/api/v1/auth/tokens").with(body: { name: "ci" }.to_json)
                                                    .to_return(status: 201, body: '{"token":"cpat_new"}', headers: JSON_HEADERS)
    stub_request(:delete, "#{BASE}/api/v1/auth/tokens/k1").to_return(status: 204)
    stub_request(:get, "#{BASE}/api/v1/guilds/9/panels").with(query: { "a" => "1" }).to_return(body: "[]", headers: JSON_HEADERS)
    patch = stub_request(:patch, "#{BASE}/api/v1/guilds/9/panels/p1").with(body: { x: 1 }.to_json).to_return(body: "{}", headers: JSON_HEADERS)
    assert_equal({ "id" => "u" }, @c.account.me)
    assert_requested me
    assert_equal "cpat_new", @c.account.tokens.create("ci")["token"]
    assert_nil @c.account.tokens.revoke("k1")
    assert_equal [], @c.account.request("get", "/guilds/9/panels", query: { a: 1 })
    @c.account.guild("9").request("PATCH", "/panels/p1", { x: 1 })
    assert_requested patch
    assert_raises(ConciergeTickets::Error) { @c.account.guild } unless ENV["CONCIERGE_GUILD_ID"]
  end

  def test_missing_account_token
    c = ConciergeTickets::Client.new(api_key: "conc_x", guild_id: "g1", base_url: BASE)
    skip if ENV["CONCIERGE_ACCOUNT_TOKEN"]
    err = assert_raises(ConciergeTickets::Error) { c.account.me }
    assert_match(/account_token/, err.message)
  end
end
