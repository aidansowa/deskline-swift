# Deskline Swift SDK

QuickBooks Desktop and Enterprise API client.

 Add the package by URL once published; use a local path dependency until then.
 Real-file behaviour is verified only
where deskline.dev states it.

Warning: never embed a Deskline secret key in a shipped client app. Anyone can extract it. Call Deskline from your server, or use a read-only key scoped to one connection where the risk is acceptable.

```
let client = DesklineClient(baseUrl:"https://deskline.dev", apiKey:ProcessInfo.processInfo.environment["DESKLINE_SECRET_KEY"]!)
let page = try await client.listCustomers(conn)
```

Writes send an idempotency key by default. List helpers paginate
with stable 24-hour cursors. Errors carry status, code, message,
fix, guide URL, request ID, and details. Webhook signatures verify
against the raw body. All 35 record types have list, get, create,
and update methods. Void exists on the 12 posting types that
support it. Reports, inventory, attachments, webhooks, change
feed, custom-field definitions, enterprise, sample, status, and
API keys are included.
