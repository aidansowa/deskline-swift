# Deskline Swift SDK

Swift client for the Deskline unified API.

Version 0.1.0 is published and indexed by Swift Package Index. Add it with Swift Package Manager:

```swift
.package(url: "https://github.com/aidansowa/deskline-swift", exact: "0.1.0")
```

Then add the `Deskline` product to your target dependencies and `import Deskline`.

Warning: never embed a Deskline secret key in a shipped client app. Anyone can extract it. Call Deskline from your server, or use a read-only key scoped to one connection where the risk is acceptable.

```
let client = DesklineClient(baseUrl:"https://deskline.dev", apiKey:ProcessInfo.processInfo.environment["DESKLINE_SECRET_KEY"]!)
let page = try await client.listCustomers(conn)
```

Writes send an idempotency key by default. List helpers paginate
with stable 24-hour cursors. Errors carry status, code, message,
fix, guide URL, request ID, and details. Webhook signatures verify
against the raw body. All 63 record types have list, get, create,
and update methods. Void exists on the 12 posting types that
support it. Reports, inventory, attachments, webhooks, change
feed, custom-field definitions, enterprise, sample, status, and
API keys are included.
