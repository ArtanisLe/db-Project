# Redis key design (Redis 7.2)

| Key | Type | Fields / members | TTL |
|---|---|---|---|
| `session:<token_digest>` | Hash | `user_id`, `device`, `created_at`, `last_seen` (ISO UTC) | 30 days, reset on activity |
| `cart:<cart_id>` | Hash | `revision`, `user_id`, `last_device`, `items` (JSON `{"<variant_id>": qty}`) | 24 hours, rebuilt from MySQL on a miss |
| `recent:<user_id>` | Sorted set | member = `product_id`, score = last view time (epoch ms) | 30 days |

`token_digest` = SHA-256 hex of the session token.

## Writing

Session on login:
```
HSET session:<digest> user_id 1 device tablet created_at 2026-12-04T03:05:00Z last_seen 2026-12-04T03:05:00Z
EXPIRE session:<digest> 2592000
```

Cart after a MySQL commit (`cart_refresh.lua` skips older revisions):
```
EVAL "<contents of cart_refresh.lua>" 1 cart:8 2 1 tablet '{"250102":1,"71202":1}' 86400
```

Recent views (keep the latest 20):
```
ZADD recent:1 <epoch_ms> 2501
ZREMRANGEBYRANK recent:1 0 -21
EXPIRE recent:1 2592000
```

## Reading

- Who is this request: `HGETALL session:<digest>`
- Q7: active `cart_id`s from MySQL, then pipelined `HGETALL cart:<id>`; rebuild missing keys from MySQL
- Recently viewed: `ZREVRANGE recent:1 0 4`
