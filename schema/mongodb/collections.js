db = db.getSiblingDB("ecommerce");

// _id = product_id; price and stock live in MySQL
db.createCollection("products", {
  validator: {
    $jsonSchema: {
      bsonType: "object",
      required: ["_id", "category", "name", "brand", "attributes", "variants"],
      properties: {
        _id:        { bsonType: ["int", "long"] },
        category:   { enum: ["headphones", "fashion", "home décor",
                             "smartphones & accessories", "kitchen", "books"] },
        name:       { bsonType: "string" },
        brand:      { bsonType: "string" },
        attributes: { bsonType: "object" },
        variants: {
          bsonType: "array",
          minItems: 1,
          items: {
            bsonType: "object",
            required: ["variant_id"],
            properties: {
              variant_id:   { bsonType: ["int", "long"] },
              color:        { bsonType: "string" },
              color_family: { bsonType: "string" },
              size:         { enum: ["XS", "S", "M", "L", "XL", "XXL"] }
            }
          }
        }
      }
    }
  }
});

db.products.createIndex({ category: 1 });
db.products.createIndex({ category: 1, "variants.color_family": 1 });
db.products.createIndex({ category: 1, "variants.size": 1 });
db.products.createIndex({ "variants.variant_id": 1 }, { unique: true });

db.createCollection("events", {
  validator: {
    $jsonSchema: {
      bsonType: "object",
      required: ["event_id", "user_id", "session_id", "event_type", "occurred_at"],
      properties: {
        event_id:    { bsonType: "string" },
        user_id:     { bsonType: ["int", "long", "null"] },
        session_id:  { bsonType: "string" },
        event_type:  { enum: ["product_view", "search", "product_click",
                              "page_engagement", "cart_add", "cart_remove"] },
        occurred_at: { bsonType: "date" },
        product_id:  { bsonType: ["int", "long"] },
        page_view_id:        { bsonType: "string" },
        query_text:          { bsonType: "string" },
        normalized_query:    { bsonType: "string" },
        source_page:         { bsonType: "string" },
        visible_duration_ms: { bsonType: ["int", "long"] },
        cart_id:    { bsonType: ["int", "long"] },
        variant_id: { bsonType: ["int", "long"] },
        quantity:   { bsonType: ["int", "long"] }
      }
    }
  }
});

db.events.createIndex({ event_id: 1 }, { unique: true });
db.events.createIndex({ user_id: 1, event_type: 1, occurred_at: -1 });
