# Concierge Ruby SDK

Official Ruby client for [Concierge](https://conciergetickets.net), Discord-native customer support.
It covers the REST API, all 208 tools (the full-control MCP API) and webhook verification.
It uses only the Ruby standard library (`net/http`, `json`, `openssl`).

## Install

```ruby
gem "concierge_tickets"
```

Ruby 3.0+.

## Authentication

There are two kinds of key:

| Key | Used by | Where to create it | Env var |
|---|---|---|---|
| API key (`conc_...`) | REST resources (`client.tickets`, ...) | Dashboard → Settings → API Keys | `CONCIERGE_API_KEY` |
| MCP key | `client.tools` | Dashboard → panel → MCP / AI agents | `CONCIERGE_MCP_KEY` |

Both are scoped to one Discord server, so you also pass its ID (`guild_id:` or `CONCIERGE_GUILD_ID`).

```ruby
require "concierge_tickets"

client = ConciergeTickets::Client.new(api_key: "conc_...", mcp_key: "...", guild_id: "123456789012345678")
client = ConciergeTickets::Client.new # reads the env vars
```

## REST quickstart

```ruby
client.tickets.list(status: "OPEN", limit: 20, offset: 0) # { "tickets" => [...], "total" => n }
client.tickets.each(status: "OPEN") { |t| puts t["number"] } # every page (Enumerator without a block)
client.tickets.search("refund")
client.tickets.get(ticket_id)
client.tickets.update(ticket_id, { priority: "URGENT", tags: ["billing"] })

client.agents.list; client.agents.get(agent_id)
client.customers.list(vip: true); client.customers.get(discord_user_id)
client.tags.list

article = client.kb.create({ title: "Refunds", content: "..." })
client.kb.update(article["id"], { status: "published" })
client.kb.delete(article["id"])

client.transcripts.list(limit: 10); client.transcripts.get(ticket_id)
client.analytics.summary(days: 30); client.analytics.peak_hours; client.analytics.export(format: "csv")
client.csat.summary # { "average", "count", "distribution" }
client.csat.responses(min_rating: 4)
```

Responses are plain Hashes/Arrays with the API's camelCase string keys (see the API's OpenAPI schemas).

## Account token (full account access)

An account token (`cpat_...`) acts as you on every dashboard route across all servers you manage. It is only used by `client.account`; never for the `/ext` REST API.

```ruby
client = ConciergeTickets::Client.new(account_token: "cpat_...", guild_id: "123") # or CONCIERGE_ACCOUNT_TOKEN
client.account.me
client.account.guilds
new_token = client.account.tokens.create("ci")   # new_token["token"] is shown once
client.account.tokens.revoke(new_token["id"])
client.account.request("GET", "/guilds/123/panels")  # any /api/v1 dashboard route
client.account.guild.request("PATCH", "/panels/p1", { name: "Support" })
```

## Tools

Every tool has a method with snake_case keyword arguments. They are generated from the tool catalog:

```ruby
client.tools.reply_to_ticket(ticket_id: tid, content: "On it!")
client.tools.set_priority(ticket_id: tid, priority: "HIGH")

# Any tool by name, arguments exactly as the API takes them:
client.tools.call("close_ticket", { "ticketId" => tid, "reason" => "solved" })
client.tools.list # => [{ "name" => ..., "description" => ..., "inputSchema" => ... }, ...]
```

Results are JSON-parsed when the tool returns JSON text. A tool that reports a failure raises `ToolError`.
`nil` keyword arguments are not sent. To send an explicit `null`, use `tools.call`.
The client handles the MCP session (initialize, session ID, re-initializing once if the session expires).

Regenerate after the catalog changes: update `spec/tools.json`, then run `rake generate`.

## Webhooks

Concierge signs each delivery with `X-Concierge-Signature`, the hex HMAC-SHA256 of the raw body under your webhook secret.
Always verify the **raw** body (`request.raw_post` in Rails, `req.body.read` in Rack):

```ruby
begin
  event = ConciergeTickets::Webhook.construct_event(raw_body, signature_header, secret)
rescue ConciergeTickets::WebhookVerificationError
  # respond 400
end

ConciergeTickets::Webhook.verify(raw_body, signature_header, secret) # => true / false
```

The signature does not include a timestamp, so both helpers reject events whose body `timestamp` is more than
`tolerance:` seconds (default 300) from now. Pass `tolerance: nil` to turn that check off.
Events: `ticket_created`, `ticket_closed`, `ticket_assigned`, `ticket_escalated`, `ticket_message`, `csat_received`,
`agent_status_changed`, `test`.

There are receivers for [Rack](examples/rack_webhook.ru) and [Rails](examples/rails_webhooks_controller.rb).

## Errors

All errors live under `ConciergeTickets::`:

| Error | When |
|---|---|
| `AuthenticationError` | 401: missing or invalid key |
| `PermissionError` | 403: key belongs to another server |
| `NotFoundError` | 404 |
| `RateLimitError` | 429 after retries (`#retry_after`) |
| `ToolError` | tool returned `isError`, or a JSON-RPC error |
| `APIError` | any other error (base of all the above; `#status`, `#code`, `#body`) |
| `Error` | base of everything, including missing configuration |

## Retries and configuration

```ruby
ConciergeTickets::Client.new(
  api_key: nil, mcp_key: nil, guild_id: nil,
  base_url: "https://api.conciergetickets.net", # or CONCIERGE_BASE_URL
  timeout: 30,       # seconds (open/read/write)
  max_retries: 2
)
```

429 responses are always retried. 5xx responses and network errors are retried only for idempotent requests
(GET/PATCH/DELETE, `tools.list`), so a create is never applied twice. The delay is exponential (0.5s, 1s, 2s...,
capped at 8s) unless the server sends `Retry-After`.

## Development

```bash
bundle install
bundle exec rake test
```

## License

MIT
