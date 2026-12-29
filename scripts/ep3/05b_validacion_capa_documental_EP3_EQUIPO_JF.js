// ============================================================
// EP3 · IDY1103 · Equipo JF · Script 05b: conciliación y consultas críticas en MongoDB
// mongosh conectado a db_ep3_equipo_jf (pegar completo) · Se compara con el script 05a
// Detalle: README_scripts_EP3_EQUIPO_JF.txt
// ============================================================

print("validacion capa documental medido_en: " + new Date().toISOString());

const completo = [ { $unionWith: { coll: "cuarentena", pipeline: [ { $replaceWith: "$documento" } ] } } ];
const dec = v => (v === undefined || v === null) ? "0" : v.toString();

// ------------------------------------------------------------
// PARTE A: conciliación contra la capa raw
// ------------------------------------------------------------
print("=== PARTE A: conciliación ===");
const a = db.orders.aggregate([ ...completo,
  { $group: { _id: null,
      pedidos: { $sum: 1 },
      suma_total_amount: { $sum: "$total_amount" },
      items: { $sum: { $size: "$items" } },
      suma_items: { $sum: { $sum: { $map: { input: "$items", as: "i",
                      in: { $multiply: [ "$$i.qty", "$$i.unit_price" ] } } } } },
      pagos: { $sum: { $size: "$payments" } },
      suma_pagos: { $sum: { $sum: "$payments.amount" } } } }
]).toArray()[0];
print("pedidos (orders+cuarentena)   " + a.pedidos              + "   raw: 20000");
print("suma total_amount             " + dec(a.suma_total_amount) + "   raw: 7649815200.34");
print("items embebidos               " + a.items                + "   raw: 100000");
print("suma qty*unit_price (items)   " + dec(a.suma_items)        + "   raw: 7649815200.34");
print("pagos embebidos               " + a.pagos                + "   raw: 15000");
print("suma amount (pagos)           " + dec(a.suma_pagos)        + "   raw: 1518433038.63");

// ------------------------------------------------------------
// PARTE B: consultas críticas de la EP2 (fecha de corte fija)
// ------------------------------------------------------------
const DIA = 24 * 60 * 60 * 1000;
const maxOrder = db.orders.aggregate([ ...completo, { $group: { _id: null, m: { $max: "$order_ts" } } } ]).toArray()[0].m;
const maxPaid  = db.orders.aggregate([ ...completo, { $unwind: "$payments" },
                   { $group: { _id: null, m: { $max: "$payments.paid_ts" } } } ]).toArray()[0].m;
const corteQ1 = new Date(maxOrder.getTime() - 30 * DIA);
const corteQ3 = new Date(maxPaid.getTime()  - 30 * DIA);
print("=== PARTE B: consultas EP2 ===");
print("corte Q1 (orders):   " + corteQ1.toISOString());
print("corte Q3 (payments): " + corteQ3.toISOString());

// CONSULTA 1 - Top 10 productos por ingresos (30 días, sin cancelados)
print("--- Consulta 1: top 10 productos por ingresos ---");
db.orders.aggregate([ ...completo,
  { $match: { order_ts: { $gte: corteQ1 }, status: { $ne: "CANCELLED" } } },
  { $unwind: "$items" },
  { $group: { _id: "$items.product_id",
              ingresos: { $sum: { $multiply: [ "$items.qty", "$items.unit_price" ] } } } },
  { $sort: { ingresos: -1 } },
  { $limit: 10 },
  { $lookup: { from: "products", localField: "_id", foreignField: "_id", as: "p" } },
  { $project: { _id: 0, category: { $first: "$p.category" }, product_name: { $first: "$p.product_name" }, ingresos: 1 } }
]).forEach(r => print(String(r.category).padEnd(14) + String(r.product_name).padEnd(16) + dec(r.ingresos)));

// CONSULTA 2 - Top 20 clientes mayoristas por monto pagado
print("--- Consulta 2: top 20 mayoristas por monto pagado ---");
db.orders.aggregate([ ...completo,
  { $match: { status: "PAID", "customer.segment": "Mayorista" } },
  { $group: { _id: "$customer.customer_id",
              full_name: { $first: "$customer.full_name" },
              city: { $first: "$customer.city" },
              pedidos_pagados: { $sum: 1 },
              monto_pagado: { $sum: "$total_amount" } } },
  { $sort: { monto_pagado: -1 } },
  { $limit: 20 }
]).forEach(r => print(String(r._id).padEnd(6) + String(r.full_name).padEnd(16) + String(r.city).padEnd(12)
                      + String(r.pedidos_pagados).padEnd(4) + dec(r.monto_pagado)));

// CONSULTA 3 - Conciliación de cobros por región y medio de pago (30 días)
print("--- Consulta 3: cobros por región y medio de pago ---");
db.orders.aggregate([ ...completo,
  { $unwind: "$payments" },
  { $match: { "payments.paid_ts": { $gte: corteQ3 } } },
  { $group: { _id: { region: "$store.region", method: "$payments.method" },
              pagos: { $sum: 1 },
              monto_cobrado: { $sum: "$payments.amount" } } },
  { $sort: { monto_cobrado: -1 } }
]).forEach(r => print(String(r._id.region).padEnd(12) + String(r._id.method).padEnd(10)
                      + String(r.pagos).padEnd(6) + dec(r.monto_cobrado)));

print("fin validacion: " + new Date().toISOString());
