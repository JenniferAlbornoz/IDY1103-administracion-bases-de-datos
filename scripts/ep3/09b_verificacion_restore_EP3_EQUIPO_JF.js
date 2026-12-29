// ==================================================================
// EP3 · IDY1103 · Equipo JF · Script 09b: verificación de la restauración (original vs restaurada)
// mongosh conectado a Atlas como jealbornoz_db_user
// Detalle: README_scripts_EP3_EQUIPO_JF.txt
// ==================================================================
print("inicio verificacion restore: " + new Date().toISOString());
const ORIG = db.getSiblingDB("db_ep3_equipo_jf");
const REST = db.getSiblingDB("db_ep3_restore_prueba");
let ok = 0, fallas = 0;
const marca = (c) => { c ? ok++ : fallas++; return c ? "[OK]   " : "[FALLA]"; };

const cols = ORIG.getCollectionNames().filter(c => !c.startsWith("system.")).sort();

print("\n[1] conteo de documentos por coleccion");
cols.forEach(c => {
  const a = ORIG.getCollection(c).countDocuments({});
  const b = REST.getCollection(c).countDocuments({});
  print(`  ${marca(a === b)} ${c.padEnd(20)} original=${String(a).padStart(6)}  restaurado=${String(b).padStart(6)}`);
});
const extra = REST.getCollectionNames().filter(c => !c.startsWith("system.") && !cols.includes(c));
if (extra.length) print(`  ${marca(false)} colecciones que sobran en la restaurada: ${extra.join(", ")}`);

print("\n[2] sumas de control (exactas, Decimal128)");
const suma = (dbx, col, expr) => {
  const r = dbx.getCollection(col).aggregate([{ $group: { _id: null, v: { $sum: expr } } }]).toArray();
  return r.length ? r[0].v.toString() : "0";
};
[
  ["raw_orders",      "$total_amount",                      "raw_orders.total_amount"],
  ["raw_order_items", { $multiply: ["$qty", "$unit_price"] }, "raw_order_items.qty*unit_price"],
  ["raw_payments",    "$amount",                            "raw_payments.amount"],
  ["raw_products",    "$price",                             "raw_products.price"],
  ["orders",          "$total_amount",                      "orders.total_amount"],
  ["cuarentena",      "$documento.total_amount",            "cuarentena.total_amount"]
].forEach(([col, expr, etiqueta]) => {
  const a = suma(ORIG, col, expr), b = suma(REST, col, expr);
  print(`  ${marca(a === b)} ${etiqueta.padEnd(32)} ${a}  |  ${b}`);
});

print("\n[3] 3 pedidos al azar: documento completo identico");
ORIG.orders.aggregate([{ $sample: { size: 3 } }]).toArray().forEach(d => {
  const r = REST.orders.findOne({ _id: d._id });
  print(`  ${marca(r !== null && EJSON.stringify(d) === EJSON.stringify(r))} orders _id=${d._id}`);
});

print("\n[4] indices restaurados");
cols.forEach(c => {
  const a = ORIG.getCollection(c).getIndexes().map(i => i.name).sort().join(",");
  const b = REST.getCollection(c).getIndexes().map(i => i.name).sort().join(",");
  print(`  ${marca(a === b)} ${c.padEnd(20)} ${a}`);
});

print(`\nresultado: ${ok} controles OK, ${fallas} con diferencias`);
print("fin verificacion restore: " + new Date().toISOString());

// ---- LIMPIEZA: ejecutar SOLO despues de guardar las capturas ----
// db.getSiblingDB("db_ep3_restore_prueba").dropDatabase()
