# frozen_string_literal: true

require_relative "test_helper"

class TestRest < Minitest::Test
  def setup
    @sleeps = []
    @client = ConciergeTickets::Client.new(api_key: "conc_x", guild_id: "g1", base_url: BASE, sleeper: @sleeps.method(:<<))
  end

  def test_list_tickets_sends_auth_query_and_user_agent
    stub = stub_request(:get, "#{EXT}/tickets").with(
      query: { "status" => "OPEN", "userId" => "u1", "limit" => "5", "offset" => "10" },
      headers: { "Authorization" => "Bearer conc_x", "User-Agent" => "concierge-ruby/#{ConciergeTickets::VERSION}" }
    ).to_return(body: '{"tickets":[{"id":"t1"}],"total":1}', headers: JSON_HEADERS)
    assert_equal({ "tickets" => [{ "id" => "t1" }], "total" => 1 }, @client.tickets.list(status: "OPEN", user_id: "u1", limit: 5, offset: 10))
    assert_requested stub
  end

  def test_update_and_kb_crud
    stub_request(:patch, "#{EXT}/tickets/t1").with(body: { priority: "HIGH" }.to_json)
                                             .to_return(body: '{"id":"t1","priority":"HIGH"}', headers: JSON_HEADERS)
    assert_equal "HIGH", @client.tickets.update("t1", { priority: "HIGH" })["priority"]
    stub_request(:post, "#{EXT}/kb").to_return(status: 201, body: '{"id":"a1"}', headers: JSON_HEADERS)
    stub_request(:delete, "#{EXT}/kb/a1").to_return(status: 204)
    assert_equal({ "id" => "a1" }, @client.kb.create({ title: "T", content: "C" }))
    assert_nil @client.kb.delete("a1")
  end

  def test_other_resources
    stub_request(:get, "#{EXT}/customers").with(query: { "vip" => "true" }).to_return(body: "[]", headers: JSON_HEADERS)
    stub_request(:get, "#{EXT}/csat/responses").with(query: { "minRating" => "4" }).to_return(body: "[]", headers: JSON_HEADERS)
    stub_request(:get, "#{EXT}/analytics/export").with(query: { "format" => "csv" })
                                                 .to_return(body: "a,b\n1,2", headers: { "Content-Type" => "text/csv" })
    assert_equal [], @client.customers.list(vip: true)
    assert_equal [], @client.csat.responses(min_rating: 4)
    assert_equal "a,b\n1,2", @client.analytics.export(format: "csv")
  end

  def test_typed_errors
    { 401 => ConciergeTickets::AuthenticationError, 403 => ConciergeTickets::PermissionError,
      404 => ConciergeTickets::NotFoundError, 400 => ConciergeTickets::APIError }.each do |status, klass|
      stub_request(:get, "#{EXT}/agents/a").to_return(status: status, body: '{"error":"nope","code":"X"}', headers: JSON_HEADERS)
      err = assert_raises(klass) { @client.agents.get("a") }
      assert_equal [status, "X", "nope"], [err.status, err.code, err.message]
    end
  end

  def test_retries_429_with_retry_after_then_5xx_then_success
    stub_request(:get, "#{EXT}/tags").to_return({ status: 429, headers: { "Retry-After" => "3" } }, { status: 503 },
                                                { body: "[]", headers: JSON_HEADERS })
    assert_equal [], @client.tags.list
    assert_equal [3.0, 1.0], @sleeps
  end

  def test_rate_limit_error_after_retries
    stub_request(:get, "#{EXT}/tags").to_return(status: 429, body: '{"error":"slow"}', headers: JSON_HEADERS.merge("Retry-After" => "1"))
    err = assert_raises(ConciergeTickets::RateLimitError) { @client.tags.list }
    assert_equal 1.0, err.retry_after
  end

  def test_post_not_retried_on_5xx
    stub = stub_request(:post, "#{EXT}/kb").to_return(status: 500, body: '{"error":"boom"}', headers: JSON_HEADERS)
    assert_raises(ConciergeTickets::APIError) { @client.kb.create({ title: "T", content: "C" }) }
    assert_requested stub, times: 1
  end

  def test_env_fallbacks
    env = { "CONCIERGE_API_KEY" => "envkey", "CONCIERGE_GUILD_ID" => "g9", "CONCIERGE_BASE_URL" => "https://x.test/" }
    old = env.keys.to_h { |k| [k, ENV[k]] }
    env.each { |k, v| ENV[k] = v }
    c = ConciergeTickets::Client.new
    assert_equal ["envkey", "g9", "https://x.test"], [c.api_key, c.guild_id, c.base_url]
  ensure
    old.each { |k, v| ENV[k] = v }
  end

  def test_each_pages_by_offset
    offsets = []
    stub_request(:get, %r{\A#{EXT}/tickets\?}).to_return do |req|
      q = URI.decode_www_form(req.uri.query).to_h
      offsets << q["offset"]
      data = (0..4).map { |i| { id: i.to_s } }[q["offset"].to_i, q["limit"].to_i]
      { body: { tickets: data, total: 5 }.to_json, headers: JSON_HEADERS }
    end
    assert_equal %w[0 1 2 3 4], @client.tickets.each(page_size: 2).map { |t| t["id"] }
    assert_equal %w[0 2 4], offsets
  end

  def test_csat_summary
    body = { "average" => 4.5, "count" => 2, "distribution" => { "4" => 1, "5" => 1 } }
    stub_request(:get, "#{EXT}/csat").to_return(body: body.to_json, headers: JSON_HEADERS)
    assert_equal body, @client.csat.summary
  end
end
