// ============================================================
// EP3 · IDY1103 · Equipo JF · Script 04 (v2): capa documental y cuarentena
// mongosh conectado a db_ep3_equipo_jf (pegar completo)
// Detalle: README_scripts_EP3_EQUIPO_JF.txt
// ============================================================

print("inicio capa documental: " + new Date().toISOString());

// Limpieza de un temporal de un intento anterior (v1 usaba un nombre
// con guion bajo inicial, que mongosh no permite leer como db._nombre).
db.getCollection("_tmp_orders_build").drop();

// ------------------------------------------------------------
// 0) Índices de apoyo sobre la capa raw
//    Sin ellos, cada $lookup recorrería la colección completa
//    (20.000 pedidos x 100.000 ítems). Equivalen al índice de la
//    EP2 idx_ep2_oi_order (clave de JOIN de order_items).
// ------------------------------------------------------------
db.raw_order_items.createIndex({ order_id: 1 }, { name: "idx_raw_oi_order" });
db.raw_payments.createIndex({ order_id: 1 }, { name: "idx_raw_pay_order" });
print("0) índices de apoyo creados");

// ------------------------------------------------------------
// 1) Colecciones de referencia (dimensiones)
//    _id = clave natural de Oracle (reemplaza la PRIMARY KEY y
//    garantiza unicidad sin un índice adicional).
// ------------------------------------------------------------
db.raw_stores.aggregate([
  { $sort: { store_id: 1 } },
  { $project: { _id: "$store_id", store_name: 1, region: 1 } },
  { $out: "stores" }
]);
db.raw_customers.aggregate([
  { $sort: { customer_id: 1 } },
  { $project: { _id: "$customer_id", full_name: 1, email: 1, created_at: 1, city: 1, segment: 1 } },
  { $out: "customers" }
]);
db.raw_products.aggregate([
  { $sort: { product_id: 1 } },
  { $project: { _id: "$product_id", product_name: 1, category: 1, price: 1, is_active: 1 } },
  { $out: "products" }
]);
print("1) stores, customers, products listos");

// ------------------------------------------------------------
// 2) Pedidos con su detalle EMBEBIDO
//    - items[]    : líneas del pedido (antes ep2_order_items)
//    - payments[] : pagos del pedido   (antes ep2_payments)
//    - customer{} / store{} : referencia extendida (copia de los
//      campos que las consultas usan, para evitar JOIN)
//    - reglas de calidad: se calculan en _motivos
//        R1 pedido_sin_items          : pedido sin ninguna línea
//        R2 pago_en_pedido_cancelado  : pedido CANCELLED con pagos
// ------------------------------------------------------------
db.raw_orders.aggregate([
  { $lookup: { from: "raw_order_items", localField: "order_id", foreignField: "order_id", as: "items",
      pipeline: [ { $project: { _id: 0, item_id: 1, product_id: 1, qty: 1, unit_price: 1 } } ] } },
  { $lookup: { from: "raw_payments", localField: "order_id", foreignField: "order_id", as: "payments",
      pipeline: [ { $project: { _id: 0, payment_id: 1, paid_ts: 1, method: 1, amount: 1 } } ] } },
  { $lookup: { from: "customers", localField: "customer_id", foreignField: "_id", as: "c",
      pipeline: [ { $project: { _id: 0, full_name: 1, city: 1, segment: 1 } } ] } },
  { $lookup: { from: "stores", localField: "store_id", foreignField: "_id", as: "s",
      pipeline: [ { $project: { _id: 0, store_name: 1, region: 1 } } ] } },
  { $set: {
      customer: { $mergeObjects: [ { customer_id: "$customer_id" }, { $first: "$c" } ] },
      store:    { $mergeObjects: [ { store_id: "$store_id" }, { $first: "$s" } ] },
      items_count: { $size: "$items" },
      payments_total: { $sum: "$payments.amount" },
      _motivos: { $concatArrays: [
        { $cond: [ { $eq: [ { $size: "$items" }, 0 ] }, [ "pedido_sin_items" ], [] ] },
        { $cond: [ { $and: [ { $eq: [ "$status", "CANCELLED" ] },
                             { $gt: [ { $size: "$payments" }, 0 ] } ] },
                   [ "pago_en_pedido_cancelado" ], [] ] }
      ] }
  } },
  { $project: { _id: "$order_id", order_ts: 1, status: 1, total_amount: 1,
                customer: 1, store: 1, items: 1, payments: 1,
                items_count: 1, payments_total: 1, _motivos: 1 } },
  { $out: "tmp_orders_build" }
]);
print("2) pedidos armados (temporal): " + db.tmp_orders_build.countDocuments());

// ------------------------------------------------------------
// 3) Separar: limpios -> orders  |  con observaciones -> cuarentena
// ------------------------------------------------------------
db.tmp_orders_build.aggregate([
  { $match: { _motivos: { $size: 0 } } },
  { $unset: "_motivos" },
  { $out: "orders" }
]);
db.tmp_orders_build.aggregate([
  { $match: { "_motivos.0": { $exists: true } } },
  { $project: { _id: 0,
                origen: "raw_orders",
                clave_origen: "$_id",
                motivos: "$_motivos",
                detectado_en: "$$NOW",
                estado_revision: "PENDIENTE_DECISION_DUENO",
                documento: "$$ROOT" } },
  { $unset: "documento._motivos" },
  { $out: "cuarentena" }
]);
db.tmp_orders_build.drop();
print("3) orders y cuarentena separados");

// ------------------------------------------------------------
// 4) Resumen rápido
// ------------------------------------------------------------
print("--- resumen capa documental ---");
print("stores      " + db.stores.countDocuments());
print("customers   " + db.customers.countDocuments());
print("products    " + db.products.countDocuments());
print("orders      " + db.orders.countDocuments());
print("cuarentena  " + db.cuarentena.countDocuments());
print("orders + cuarentena = " + (db.orders.countDocuments() + db.cuarentena.countDocuments()) + "   (raw_orders: " + db.raw_orders.countDocuments() + ")");
print("--- cuarentena por motivo ---");
db.cuarentena.aggregate([
  { $unwind: "$motivos" },
  { $group: { _id: "$motivos", pedidos: { $sum: 1 } } },
  { $sort: { _id: 1 } }
]).forEach(r => print(r._id.padEnd(28) + r.pedidos));
print("fin capa documental: " + new Date().toISOString());
