# db-Project

Database backend for an e-commerce platform, built on four databases. MySQL handles transactions (customers, carts, orders, payments, returns, variant price and stock). MongoDB holds the product catalog and user behavior events. Redis keeps sessions, cached carts and recently viewed items. Neo4j stores purchase relationships for "bought together" queries.

All four stores use the same `user_id`, `product_id`, `variant_id` and `order_id`, so records can be matched across databases.

## Versions

| Store | Version | Docker image |
|---|---|---|
| MySQL | 8.0 | `mysql:8.0` |
| MongoDB | 7.0 | `mongo:7.0` |
| Redis | 7.2 | `redis:7.2` |
| Neo4j | 5.26 Community | `neo4j:5.26-community` |
| Python | 3.10+ | – |

## Repository layout

```
db-Project/
├── docker-compose.yml        starts all four databases
├── schema/
│   ├── mysql/schema.sql      tables + reference data (runs automatically)
│   ├── mongodb/collections.js  validators + indexes (runs automatically)
│   ├── redis/key_design.md   key formats, plus cart_refresh.lua
│   └── neo4j/constraints.cypher
├── shared/
│   ├── config.py             ID rules, AS_OF date, reference data
│   ├── sarah_fixture.py      Sarah's fixed history + expected results
│   └── shared_conventions_en.md
├── generator/                data generators
├── queries/                  the 13 tasks
├── performance/              timing scripts and results
└── docs/                     ERD and data flow diagrams
```

## Setup

### 1. Clone

```bash
git clone https://github.com/ArtanisLe/db-Project.git
cd db-Project
```

### 2. Start the databases

```bash
docker compose up -d
docker compose ps
```

All four containers (`ecom-mysql`, `ecom-mongodb`, `ecom-redis`, `ecom-neo4j`) should show `Up`. On first start, MySQL runs `schema.sql` and MongoDB runs `collections.js` automatically. Give them about 30 seconds before connecting.

### 3. Create the Neo4j constraints

This is the only manual schema step.

```powershell
# Windows PowerShell
Get-Content schema/neo4j/constraints.cypher | docker exec -i ecom-neo4j cypher-shell -u neo4j -p ecommerce123
```

### 4. Check

```bash
docker exec ecom-mysql mysql -uroot -pecommerce123 -e "USE ecommerce; SHOW TABLES;"
docker exec ecom-mongodb mongosh ecommerce --quiet --eval "printjson(db.getCollectionNames())"
docker exec ecom-redis redis-cli PING
docker exec ecom-neo4j cypher-shell -u neo4j -p ecommerce123 "SHOW CONSTRAINTS YIELD name RETURN name;"
```

Expected: 17 MySQL tables, the `products` and `events` collections, `PONG`, and 4 constraints starting with `ecommerce_`.

### Connection details

| Store | Host | Credentials |
|---|---|---|
| MySQL | `localhost:3306`, database `ecommerce` | `root` / `ecommerce123` |
| MongoDB | `mongodb://localhost:27017/ecommerce` | none |
| Redis | `localhost:6379` | none |
| Neo4j | `bolt://localhost:7687`, browser at http://localhost:7474 | `neo4j` / `ecommerce123` |

## Loading data

> Generators are in progress. Commands will be added here once they're done.

Set the dataset date first. Both generators must use the same value, and all "past 30 days" / "past 6 months" data is relative to it.

```bash
$env:ECOM_AS_OF = "2026-12-05"        # Windows PowerShell
```

Load order (later steps depend on earlier ones):

1. Catalog: products and variants into MySQL, product documents into MongoDB
2. Customers, carts, orders, payments and returns into MySQL; active carts and sessions into Redis
3. Behavior events into MongoDB; recently viewed lists into Redis
4. Confirmed orders from MySQL into Neo4j

Target volumes: 10,000 users, 5,000 products, 100,000+ orders, 500,000+ events. Sarah (`user_id = 1`) gets a fixed history from `shared/sarah_fixture.py`. Running that file prints the results her queries should return:

```bash
python shared/sarah_fixture.py
```

## Running the queries

> Query files will be added under `queries/`.

| Task | Store(s) |
|---|---|
| Q1 Fashion products with attributes | MongoDB |
| Q2 Sarah's last five viewed products | MongoDB |
| Q3 Low-stock variants | MySQL |
| Q4 Fashion in blue or size L | MongoDB |
| Q5 Views per product page | MongoDB |
| Q6 Sarah's searches by frequency and time of day | MongoDB |
| Q7 Active carts: device, item count, total | MySQL + Redis |
| Q8 Sarah's orders | MySQL |
| Q9 Sarah's returns | MySQL |
| Q10 Average days between Sarah's purchases | MySQL |
| Q11 Unconverted carts in the past 30 days | MySQL |
| Q12 Products most often bought with headphones | Neo4j |
| Q13 Days since last purchase and order count per user | MySQL |
