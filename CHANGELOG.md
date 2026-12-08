# Changelog

## 0.2.0

- Account tokens (`cpat_`): new `account_token:` option (env `CONCIERGE_ACCOUNT_TOKEN`) and `client.account` (`me`, `guilds`, `tokens.list/create/revoke`, raw `request(method, path, body, query:)`, `guild(id).request(...)`) for every dashboard route.

## 0.1.0 (2026-12-08)

- Initial release: `ConciergeTickets::Client`.
- REST resources: tickets, agents, customers, tags, kb, transcripts, analytics, csat.
- `client.tools`: 208 generated tool methods plus `call` / `list` over MCP Streamable HTTP.
- `ConciergeTickets::Webhook.verify` / `construct_event` with replay tolerance.
- Retries (429 + 5xx with backoff, honours `Retry-After`), typed errors, env var configuration.
