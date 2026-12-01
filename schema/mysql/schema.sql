SET NAMES utf8mb4;
CREATE DATABASE IF NOT EXISTS ecommerce
  CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE ecommerce;

CREATE TABLE TAX_RATE (
  region_code  VARCHAR(10)   PRIMARY KEY,
  tax_rate     DECIMAL(5,4)  NOT NULL,
  CHECK (tax_rate >= 0 AND tax_rate < 1)
);

CREATE TABLE CUSTOMER (
  user_id        BIGINT        PRIMARY KEY,
  email          VARCHAR(255)  NOT NULL UNIQUE,
  password_hash  CHAR(60)      NOT NULL,
  full_name      VARCHAR(100)  NOT NULL,
  created_at     DATETIME      NOT NULL
);

CREATE TABLE ADDRESS (
  address_id   BIGINT        PRIMARY KEY,
  user_id      BIGINT        NOT NULL,
  line1        VARCHAR(255)  NOT NULL,
  city         VARCHAR(100)  NOT NULL,
  region_code  VARCHAR(10)   NOT NULL,
  postal_code  VARCHAR(20)   NOT NULL,
  country      CHAR(2)       NOT NULL,
  FOREIGN KEY (user_id)     REFERENCES CUSTOMER(user_id),
  FOREIGN KEY (region_code) REFERENCES TAX_RATE(region_code)
);

-- Provider tokens only, never card numbers or CVV
CREATE TABLE PAYMENT_METHOD (
  payment_method_id  BIGINT        PRIMARY KEY,
  user_id            BIGINT        NOT NULL,
  method_type        ENUM('credit_card','bank_account') NOT NULL,
  provider           VARCHAR(50)   NOT NULL,
  provider_token     VARCHAR(255)  NOT NULL UNIQUE,
  last4              CHAR(4)       NOT NULL,
  created_at         DATETIME      NOT NULL,
  FOREIGN KEY (user_id) REFERENCES CUSTOMER(user_id)
);

CREATE TABLE CATEGORY (
  category_id          INT           PRIMARY KEY,
  name                 VARCHAR(100)  NOT NULL UNIQUE,
  restocking_fee_pct   DECIMAL(5,2)  NOT NULL DEFAULT 0,
  return_window_days   SMALLINT      NOT NULL DEFAULT 30
);

CREATE TABLE PRODUCT (
  product_id   BIGINT        PRIMARY KEY,
  category_id  INT           NOT NULL,
  name         VARCHAR(255)  NOT NULL,
  is_active    TINYINT(1)    NOT NULL DEFAULT 1,
  FOREIGN KEY (category_id) REFERENCES CATEGORY(category_id)
);

CREATE TABLE PRODUCT_VARIANT (
  variant_id   BIGINT         PRIMARY KEY,
  product_id   BIGINT         NOT NULL,
  sku          VARCHAR(64)    NOT NULL UNIQUE,
  unit_price   DECIMAL(10,2)  NOT NULL,
  stock_qty    INT            NOT NULL,
  updated_at   DATETIME       NOT NULL,
  FOREIGN KEY (product_id) REFERENCES PRODUCT(product_id),
  CHECK (stock_qty >= 0),
  CHECK (unit_price >= 0)
);

CREATE TABLE SHIPPING_OPTION (
  shipping_option_id  INT           PRIMARY KEY,
  name                VARCHAR(50)   NOT NULL UNIQUE,
  fee                 DECIMAL(8,2)  NOT NULL,
  min_days            TINYINT       NOT NULL,
  max_days            TINYINT       NOT NULL
);

-- active_user_id enforces one active cart per customer
CREATE TABLE CART (
  cart_id         BIGINT    PRIMARY KEY,
  user_id         BIGINT    NOT NULL,
  status          ENUM('active','converted','abandoned') NOT NULL,
  revision        INT       NOT NULL DEFAULT 0,
  created_device  ENUM('laptop','tablet','phone','desktop') NOT NULL,
  last_device     ENUM('laptop','tablet','phone','desktop') NOT NULL,
  created_at      DATETIME  NOT NULL,
  updated_at      DATETIME  NOT NULL,
  converted_at    DATETIME  NULL,
  active_user_id  BIGINT AS (IF(status = 'active', user_id, NULL)) STORED,
  UNIQUE KEY uq_one_active_cart (active_user_id),
  FOREIGN KEY (user_id) REFERENCES CUSTOMER(user_id)
);

CREATE TABLE CART_ITEM (
  cart_id     BIGINT    NOT NULL,
  variant_id  BIGINT    NOT NULL,
  quantity    INT       NOT NULL,
  added_at    DATETIME  NOT NULL,
  PRIMARY KEY (cart_id, variant_id),
  FOREIGN KEY (cart_id)    REFERENCES CART(cart_id),
  FOREIGN KEY (variant_id) REFERENCES PRODUCT_VARIANT(variant_id),
  CHECK (quantity > 0)
);

CREATE TABLE CUSTOMER_ORDER (
  order_id                BIGINT         PRIMARY KEY,
  user_id                 BIGINT         NOT NULL,
  cart_id                 BIGINT         NULL UNIQUE,
  shipping_address_id     BIGINT         NOT NULL,
  shipping_option_id      INT            NOT NULL,
  status                  ENUM('pending_payment','confirmed','shipped','delivered','cancelled') NOT NULL,
  subtotal                DECIMAL(10,2)  NOT NULL,
  tax_amount              DECIMAL(10,2)  NOT NULL,
  shipping_fee            DECIMAL(10,2)  NOT NULL,
  total_amount            DECIMAL(10,2)  NOT NULL,
  placed_at               DATETIME       NOT NULL,
  confirmed_at            DATETIME       NULL,
  expected_ship_date      DATE           NOT NULL,
  expected_delivery_date  DATE           NOT NULL,
  inventory_released_at   DATETIME       NULL,
  FOREIGN KEY (user_id)             REFERENCES CUSTOMER(user_id),
  FOREIGN KEY (cart_id)             REFERENCES CART(cart_id),
  FOREIGN KEY (shipping_address_id) REFERENCES ADDRESS(address_id),
  FOREIGN KEY (shipping_option_id)  REFERENCES SHIPPING_OPTION(shipping_option_id)
);

-- item_description and unit_price are purchase-time snapshots
CREATE TABLE ORDER_ITEM (
  order_item_id     BIGINT         PRIMARY KEY,
  order_id          BIGINT         NOT NULL,
  variant_id        BIGINT         NOT NULL,
  item_description  VARCHAR(200)   NOT NULL,
  unit_price        DECIMAL(10,2)  NOT NULL,
  quantity          INT            NOT NULL,
  FOREIGN KEY (order_id)   REFERENCES CUSTOMER_ORDER(order_id),
  FOREIGN KEY (variant_id) REFERENCES PRODUCT_VARIANT(variant_id),
  CHECK (quantity > 0)
);

CREATE TABLE SHIPMENT (
  shipment_id      BIGINT        PRIMARY KEY,
  order_id         BIGINT        NOT NULL,
  carrier          VARCHAR(50)   NOT NULL,
  tracking_number  VARCHAR(100)  NOT NULL,
  status           ENUM('label_created','in_transit','delivered') NOT NULL,
  shipped_at       DATETIME      NULL,
  delivered_at     DATETIME      NULL,
  FOREIGN KEY (order_id) REFERENCES CUSTOMER_ORDER(order_id)
);

CREATE TABLE PAYMENT (
  payment_id          BIGINT         PRIMARY KEY,
  order_id            BIGINT         NOT NULL,
  payment_method_id   BIGINT         NOT NULL,
  idempotency_key     CHAR(36)       NOT NULL UNIQUE,
  provider_reference  VARCHAR(100)   NULL UNIQUE,
  amount              DECIMAL(10,2)  NOT NULL,
  status              ENUM('pending','approved','declined','unknown') NOT NULL,
  attempted_at        DATETIME       NOT NULL,
  resolved_at         DATETIME       NULL,
  FOREIGN KEY (order_id)          REFERENCES CUSTOMER_ORDER(order_id),
  FOREIGN KEY (payment_method_id) REFERENCES PAYMENT_METHOD(payment_method_id)
);

CREATE TABLE RETURN_REQUEST (
  return_id                  BIGINT        PRIMARY KEY,
  order_id                   BIGINT        NOT NULL,
  return_shipping_option_id  INT           NULL,
  label_url                  VARCHAR(500)  NOT NULL,
  status                     ENUM('initiated','in_transit','received','completed','rejected') NOT NULL,
  created_at                 DATETIME      NOT NULL,
  updated_at                 DATETIME      NOT NULL,
  FOREIGN KEY (order_id)                  REFERENCES CUSTOMER_ORDER(order_id),
  FOREIGN KEY (return_shipping_option_id) REFERENCES SHIPPING_OPTION(shipping_option_id)
);

CREATE TABLE RETURN_ITEM (
  return_item_id       BIGINT         PRIMARY KEY,
  return_id            BIGINT         NOT NULL,
  order_item_id        BIGINT         NOT NULL,
  quantity             INT            NOT NULL,
  reason               VARCHAR(255)   NOT NULL,
  resolution           ENUM('refund','exchange') NOT NULL,
  resolution_status    ENUM('pending','approved','refunded','exchanged','rejected') NOT NULL,
  refund_amount        DECIMAL(10,2)  NULL,
  restocking_fee       DECIMAL(10,2)  NOT NULL DEFAULT 0,
  exchange_variant_id  BIGINT         NULL,
  exchange_order_id    BIGINT         NULL,
  FOREIGN KEY (return_id)           REFERENCES RETURN_REQUEST(return_id),
  FOREIGN KEY (order_item_id)       REFERENCES ORDER_ITEM(order_item_id),
  FOREIGN KEY (exchange_variant_id) REFERENCES PRODUCT_VARIANT(variant_id),
  FOREIGN KEY (exchange_order_id)   REFERENCES CUSTOMER_ORDER(order_id),
  CHECK (quantity > 0)
);

CREATE TABLE RETURN_STATUS_HISTORY (
  history_id  BIGINT       PRIMARY KEY,
  return_id   BIGINT       NOT NULL,
  status      VARCHAR(30)  NOT NULL,
  changed_at  DATETIME     NOT NULL,
  FOREIGN KEY (return_id) REFERENCES RETURN_REQUEST(return_id)
);

CREATE INDEX idx_order_user_placed ON CUSTOMER_ORDER (user_id, placed_at);
CREATE INDEX idx_cart_status_created ON CART (status, created_at);

-- Must match shared/config.py
INSERT INTO TAX_RATE VALUES
  ('IL',0.0625),('TX',0.0625),('CA',0.0725),('NY',0.0400),
  ('WA',0.0650),('FL',0.0600),('MA',0.0625),('GA',0.0400);

INSERT INTO CATEGORY VALUES
  (1,'headphones',15.00,30),
  (2,'fashion',0.00,30),
  (3,'home décor',0.00,30),
  (4,'smartphones & accessories',15.00,30),
  (5,'kitchen',10.00,30),
  (6,'books',0.00,30);

INSERT INTO SHIPPING_OPTION VALUES
  (1,'Standard',5.99,5,7),
  (2,'Two-Day',12.99,2,3),
  (3,'Overnight',24.99,1,1),
  (4,'Return - Prepaid Label',0.00,5,7);
