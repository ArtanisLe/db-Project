CREATE CONSTRAINT ecommerce_user_id IF NOT EXISTS
FOR (u:User) REQUIRE u.user_id IS UNIQUE;

CREATE CONSTRAINT ecommerce_order_id IF NOT EXISTS
FOR (o:Order) REQUIRE o.order_id IS UNIQUE;

CREATE CONSTRAINT ecommerce_product_id IF NOT EXISTS
FOR (p:Product) REQUIRE p.product_id IS UNIQUE;

CREATE CONSTRAINT ecommerce_category_name IF NOT EXISTS
FOR (c:Category) REQUIRE c.name IS UNIQUE;
