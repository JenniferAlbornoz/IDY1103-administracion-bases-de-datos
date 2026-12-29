// ============================================================
// EP3 · IDY1103 · Equipo JF · Script 03b: controles de la migración en Atlas (destino)
// mongosh conectado a db_ep3_equipo_jf · Se compara con el script 03a
// Detalle: README_scripts_EP3_EQUIPO_JF.txt
// ============================================================

print("validacion_raw medido_en: " + new Date().toISOString());

// Nivel 1: conteo de documentos por colección
const colecciones = ["raw_stores", "raw_customers", "raw_products",
                     "raw_orders", "raw_order_items", "raw_payments"];
let total = 0;
print("--- Nivel 1: conteos ---");
colecciones.forEach(c => {
  const n = db.getCollection(c).countDocuments();
  total += n;
  print(c.padEnd(18) + n);
});
print("TOTAL".padEnd(18) + total + "   (Oracle: 142020)");

// Nivel 2: sumas de control ($sum sobre Decimal128 = suma exacta)
print("--- Nivel 2: sumas de control ---");
const suma = (col, expr) =>
  db.getCollection(col).aggregate([{ $group: { _id: null, v: { $sum: expr } } }]).toArray()[0].v.toString();

print("orders.total_amount".padEnd(28)        + suma("raw_orders", "$total_amount"));
print("order_items.qty*unit_price".padEnd(28) + suma("raw_order_items", { $multiply: ["$qty", "$unit_price"] }));
print("order_items.qty".padEnd(28)            + suma("raw_order_items", "$qty"));
print("payments.amount".padEnd(28)            + suma("raw_payments", "$amount"));
print("products.price".padEnd(28)             + suma("raw_products", "$price"));
print("products.activos".padEnd(28)           + suma("raw_products", { $cond: ["$is_active", 1, 0] }));

// Nivel 3: tipos de datos (un documento de muestra)
print("--- Nivel 3: tipos (muestra raw_orders) ---");
const d = db.raw_orders.findOne({ order_id: 1 });
printjson(d);
print("order_ts es fecha:        " + (d.order_ts instanceof Date));
print("total_amount es Decimal:  " + (d.total_amount._bsontype === "Decimal128"));
