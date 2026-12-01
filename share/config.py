"""Shared rules and constants for both generators: the random seed, the dataset date (AS_OF), ID numbering, and fixed reference data such as categories, shipping options, and tax rates."""
"""Keeps IDs and timestamps consistent across all four databases."""

import os
from datetime import datetime, date, timedelta
from zoneinfo import ZoneInfo

SEED = 20261130
SEED_OFFSETS = {
    "users": 1, "catalog": 2, "carts": 3, "orders": 4,
    "returns": 5, "events": 6, "sessions": 7,
}

REPORT_TZ = ZoneInfo("America/Chicago")
UTC = ZoneInfo("UTC")

# Both generators must use the same date: export ECOM_AS_OF=2026-12-05
_as_of_env = os.environ.get("ECOM_AS_OF")
AS_OF_DATE: date = (date.fromisoformat(_as_of_env) if _as_of_env
                    else datetime.now(REPORT_TZ).date())

HISTORY_DAYS = 365


def local_dt(days_ago: int, hhmm: str = "12:00") -> datetime:
    """Chicago time `days_ago` days before AS_OF, returned in UTC."""
    h, m = map(int, hhmm.split(":"))
    d = AS_OF_DATE - timedelta(days=days_ago)
    return datetime(d.year, d.month, d.day, h, m, tzinfo=REPORT_TZ).astimezone(UTC)


SARAH_USER_ID = 1
USER_ID_MIN, USER_ID_MAX = 1, 10_000

# category_id: (name, slug, first_product_id, last_product_id,
#               restocking_fee_pct, return_window_days)
CATEGORIES = {
    1: ("headphones",               "headphones",  1,    500,  15.00, 30),
    2: ("fashion",                  "fashion",     501,  2500, 0.00,  30),
    3: ("home décor",               "home_decor",  2501, 3500, 0.00,  30),
    4: ("smartphones & accessories", "smartphones", 3501, 4000, 15.00, 30),
    5: ("kitchen",                  "kitchen",     4001, 4500, 10.00, 30),
    6: ("books",                    "books",       4501, 5000, 0.00,  30),
}

PRODUCT_ID_MIN, PRODUCT_ID_MAX = 1, 5_000


def category_of(product_id: int) -> int:
    for cid, (_, _, lo, hi, _, _) in CATEGORIES.items():
        if lo <= product_id <= hi:
            return cid
    raise ValueError(f"product_id {product_id} outside all category blocks")


# variant_id = product_id * 100 + k (k = 1..99); fashion: color-major, size-minor
SIZE_ORDER = ["XS", "S", "M", "L", "XL", "XXL"]
COLOR_FAMILIES = ["black", "white", "grey", "blue", "red", "green",
                  "beige", "brown", "pink", "yellow", "purple", "orange"]


def variant_id(product_id: int, k: int) -> int:
    assert 1 <= k <= 99
    return product_id * 100 + k


def product_of_variant(vid: int) -> int:
    return vid // 100


# IDs 1..1000 in MySQL tables are reserved for Sarah; random data starts at 1001
FIXTURE_RESERVED_MAX = 1_000
RANDOM_ID_START = 1_001
RANDOM_ORDER_COUNT = 100_000

SHIPPING_OPTIONS = {   # id: (name, fee, min_days, max_days)
    1: ("Standard", 5.99, 5, 7),
    2: ("Two-Day", 12.99, 2, 3),
    3: ("Overnight", 24.99, 1, 1),
    4: ("Return - Prepaid Label", 0.00, 5, 7),
}
TAX_RATES = {          # applied to subtotal only
    "IL": 0.0625, "TX": 0.0625, "CA": 0.0725, "NY": 0.0400,
    "WA": 0.0650, "FL": 0.0600, "MA": 0.0625, "GA": 0.0400,
}

# Replacement orders (RETURN_ITEM.exchange_order_id) are not purchases
PURCHASE_STATUSES = ("confirmed", "shipped", "delivered")


def event_id(n: int) -> str:
    return f"evt_{n:010d}"


DEVICES = ["laptop", "tablet", "phone", "desktop"]
