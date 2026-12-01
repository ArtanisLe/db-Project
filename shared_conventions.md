# Shared conventions (IDs + Sarah's data)

Basically this is what we agreed on so both our generators produce data that actually lines up across the 4 databases. The real values live in `shared/config.py` and `shared/sarah_fixture.py`, so just import those, please don't copy numbers into your own scripts. If you need to change something, message the other person first and we'll add it to the revision log.

## 1. Time stuff

- Store everything in **UTC**. The only time we convert is Q6, which uses **America/Chicago** for the time-of-day buckets.
- `AS_OF` = the "today" of our dataset. We **both** need to use the same date when we generate, e.g. `export ECOM_AS_OF=2026-12-05`. If you forget, it just uses today's date, which breaks things if we generate on different days.
- Sarah's timestamps are all written like "N days before AS_OF at HH:MM Chicago time", not real dates. That way the "past 30 days" / "past 6 months" tasks still return stuff no matter when we generate.
- Heads up: if the queries use `NOW()`, we should run all of them and save results within a week or so of generating. Otherwise the 30-day window slides past Sarah's data and we'd have to regenerate.
- Seed is `20261130`. Each module adds its own offset (see `SEED_OFFSETS` in config), so rerunning gives the exact same data.

## 2. IDs

| ID | Rule | Who makes it | Where else it shows up |
|---|---|---|---|
| `user_id` | 1–10000, **Sarah is 1** | A | Mongo events, Redis session/recent, Neo4j User |
| `category_id` | fixed, 1–6 (table below) | shared constant | Neo4j Category uses `name` instead |
| `product_id` | 1–5000, split into blocks by category, so you can tell the category from the ID | B | Mongo `products._id`, Neo4j Product |
| `variant_id` | `product_id * 100 + k`, k = 1..99 | B | Mongo `variants[].variant_id`, Redis cart |
| `order_id` | Sarah 1–7, random orders 1001–101000 | A | Neo4j Order |
| `cart_id` | Sarah 1–8, random carts start at 1001 | A | Redis `cart:<cart_id>`, cart_add/cart_remove events |
| other MySQL ids (order_item, payment, return...) | 1–1000 saved for Sarah, random stuff starts at 1001 | A | only used in MySQL |
| `event_id` | `evt_0000000001` style, 1–1000 saved for Sarah | B | unique index so retries don't double count |
| `session_id`, `page_view_id` | just UUIDs | whoever generates them | not shared |

Category blocks:

| category_id | name | slug | product_ids | restocking fee |
|---|---|---|---|---|
| 1 | headphones | headphones | 1–500 | 15% |
| 2 | fashion | fashion | 501–2500 | 0% |
| 3 | home décor | home_decor | 2501–3500 | 0% |
| 4 | smartphones & accessories | smartphones | 3501–4000 | 15% |
| 5 | kitchen | kitchen | 4001–4500 | 10% |
| 6 | books | books | 4501–5000 | 0% |

Watch out for the "é" in home décor. MySQL needs `utf8mb4` or it'll mess it up. In code it's probably easier to match on the slug.

**How k works:** the first option changes slowest. For clothes it's color first, then size, and sizes go XS, S, M, L, XL, XXL. So Sarah's dress (product 601) is aqua blue XS–XL = 60101–60105, white = 60106–60110, coral = 60111–60115. If a product only has one variant, k is just 1.

Also every variant keeps the original color name *and* a `color_family` (aqua blue → blue), and sizes are stored as the short codes. Otherwise Q4 ("blue or size L") won't catch things like aqua blue.

## 3. Two definitions we need to stick to

These affect Q8, Q10, Q12 and Q13.

**What counts as a purchase:** an order that's confirmed, shipped or delivered, and is NOT a replacement order from an exchange. You can spot replacements through `RETURN_ITEM.exchange_order_id`. Q10, Q13 and the Neo4j import only count purchases. Q8 shows all of Sarah's orders though, including the replacement.

**Money:**
- tax = subtotal × the region's tax rate (no tax on shipping), rounded to the cent
- total = subtotal + tax + shipping_fee
- restocking fee = returned line amount × the category %
- refund = line amount − restocking fee

## 4. Who's waiting on who

We can mostly work at the same time. There are only 2 places where one of us needs something from the other:

1. B's cart_add/cart_remove events for the random users need A's exported `carts.csv` and `cart_items.csv`, so the cart_ids are real. Views, searches and clicks don't need anything from A.
2. The Neo4j import needs the confirmed orders + order lines that A exports from MySQL.

Sarah's stuff doesn't depend on anything, we each just write our part straight from `sarah_fixture.py`.

## 5. Sarah's history

Sarah Johnson, sarah.johnson@example.com, 1420 W Wrightwood Ave, Chicago, IL 60614 (so 6.25% tax). Payment method 1 is a Visa ····4242, payment method 2 is a bank account ····6789. We only store the provider tokens, never the actual card number.

### Orders (7 total: 6 real purchases + 1 replacement)

All her order times are between 8am and 5pm Chicago time on purpose. If one was at like 9pm, it'd already be the next day in UTC and Q10's DATEDIFF would come out slightly different.

| order_id | days ago | items | shipping | paid with | status | total |
|---|---|---|---|---|---|---|
| 1 | 320 | cotton t-shirt navy/L ×2, paperback book | Standard | Visa | delivered | 76.65 |
| 2 | 245 | **PulseBuds Mini earbuds**, phone case | Two-Day | Visa | delivered | 124.54 |
| 3 | 160 | throw pillow ×2, pour-over coffee set | Standard | bank | delivered | 140.93 |
| 4 | 88 | canvas tote | Standard | Visa | delivered | 53.80 |
| 5 | 30 | **AeroSound headphones**, dress aqua blue/S, ceramic vase (the order from the story) | Two-Day | Visa | delivered | 377.95 |
| 6 | 2 | mug set, scented candle | Standard | bank | shipped | 63.37 |
| 7 | 21 | dress aqua blue/M (replacement from the exchange, $0) | Standard | – | delivered | 0.00 |

### Returns (2)

| return_id | from order | item | what happened | refund | restocking fee |
|---|---|---|---|---|---|
| 1 | 5 | dress size S, too small | swapped for M, the replacement is order 7 | – | 0.00 |
| 2 | 2 | PulseBuds Mini, uncomfortable | refunded | 67.99 | 12.00 |

Both have the full status history: initiated → in_transit → received → completed.

### Carts (8, and they cover all 4 devices)

- **Cart 6** is the one from the story. She starts it on her tablet (adds the headphones), then adds the dress and vase on her laptop, and it turns into order 5.
- **Cart 8** is her only active cart right now. Started on her phone, last edited on her tablet. It has the sand vase and the navy/M t-shirt, total 88.50, revision = 2.
- **Cart 5** she abandoned on a desktop 50 days ago.
- The rest all converted into their matching orders.

In Redis she has 2 live sessions, one on the tablet and one on the laptop.

### Behavior events

- **Views:** 14 total, from 200 days ago up to yesterday. One is older than 6 months so we can check the window filter actually works. She also views the headphones a few times, which tests that Q2 removes duplicates.
- **Searches:** 13 total. One is 33 days ago (Q6 should leave it out) and 12 are in the last 30 days. Some are the same term with different caps/spaces ("Headphones" vs "headphones", "Summer Dress " with a trailing space), and a few sit right on the edges, 06:00, 18:00 and 05:59, to test the time buckets.

## 6. What the results should be

If you run `python shared/sarah_fixture.py` it prints all of this.

| task | expected for Sarah |
|---|---|
| Q2 | vase 2501 → t-shirt 712 → AeroSound headphones 101 → candle 2615 → mug set 4021 |
| Q6 | 12 searches. headphones / summer dress / ceramic vase 2 each, everything else 1. night 2, morning 4, afternoon 2, evening 4 |
| Q7 | cart 8, last device tablet, 2 items, 88.50 |
| Q8 | 7 orders, totals like in the table above |
| Q9 | 2 rows: the exchange (no refund, fee 0.00) and the refund (67.99, fee 12.00) |
| Q10 | 63.6 days on average (gaps: 28, 58, 72, 85, 75) |
| Q13 | Sarah: 2 days since last purchase, 6 orders |

Once the queries work, check Sarah's numbers against this first. If those are right, then we worry about speed on the full dataset.

## 7. Quick check against the assignment

| Assignment want | we have |
|---|---|
| 5+ orders in the past 12 months | 6 purchases, 320 days ago to 2 days ago |
| at least one with headphones | orders 2 and 5 |
| at least one return | 2 (an exchange and a refund) |
| views in the past 6 months | 13 |
| searches in the past 30 days | 12 |
| carts on 2+ devices | phone, tablet, laptop and desktop |
