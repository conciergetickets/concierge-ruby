# frozen_string_literal: true

require_relative "test_helper"

class TestWebhook < Minitest::Test
  SECRET = "whsec_test"
  W = ConciergeTickets::Webhook

  def signed(time = Time.now.utc)
    body = { event: "ticket_created", timestamp: time.iso8601(3), data: { ticketId: "t1" } }.to_json
    [body, OpenSSL::HMAC.hexdigest("SHA256", SECRET, body)]
  end

  def test_valid
    body, sig = signed
    assert W.verify(body, sig, SECRET)
    assert_equal({ "ticketId" => "t1" }, W.construct_event(body, sig, SECRET)["data"])
  end

  def test_tampered_or_wrong_secret
    body, sig = signed
    refute W.verify("#{body} ", sig, SECRET)
    refute W.verify(body, sig, "other")
    refute W.verify(body, nil, SECRET)
    assert_raises(ConciergeTickets::WebhookVerificationError) { W.construct_event(body, "00" * 32, SECRET) }
  end

  def test_replay_tolerance
    body, sig = signed(Time.now.utc - 600)
    refute W.verify(body, sig, SECRET)
    assert W.verify(body, sig, SECRET, tolerance: nil)
    assert W.verify(body, sig, SECRET, tolerance: 3600)
  end
end
