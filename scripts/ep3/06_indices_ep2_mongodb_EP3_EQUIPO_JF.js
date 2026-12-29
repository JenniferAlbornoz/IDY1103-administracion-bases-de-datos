// ============================================================
// EP3 · IDY1103 · Equipo JF · Script 06: índices equivalentes a la EP2 y medición ANTES/DESPUÉS
// mongosh conectado a db_ep3_equipo_jf (pegar completo)
// Detalle: README_scripts_EP3_EQUIPO_JF.txt
// ============================================================

print("inicio indices: " + new Date().toISOString());

// Fechas de corte fijas (mismas reglas que el script 05b)
const DIA = 24 * 60 * 60 * 1000;
const maxOrder = db.orders.aggregate([{ $group: { _id: null, m: { $max: "$order_ts" } } }]).toArray()[0].m;
const maxPaid  = db.orders.aggregate([{ $unwind: "$payments" }, { $group: { _id: null, m: { $max: "$payments.paid_ts" } } }]).toArray()[0].m;
const corteQ1 = new Date(maxOrder.getTime() - 30 * DIA);
const corteQ3 = new Date(maxPaid.getTime()  - 30 * DIA);

// Consultas críticas de la EP2 (vista de negocio sobre orders)
const Q = {
  "Q1 top10 productos": [
    { $match: { order_ts: { $gte: corteQ1 }, status: { $ne: "CANCELLED" } } },
    { $unwind: "$items" },
    { $group: { _id: "$items.product_id", ingresos: { $sum: { $multiply: ["$items.qty", "$items.unit_price"] } } } },
    { $sort: { ingresos: -1 } }, { $limit: 10 }
  ],
  "Q2 top20 mayoristas": [
    { $match: { status: "PAID", "customer.segment": "Mayorista" } },
    { $group: { _id: "$customer.customer_id", pedidos: { $sum: 1 }, monto: { $sum: "$total_amount" } } },
    { $sort: { monto: -1 } }, { $limit: 20 }
  ],
  "Q3 cobros region/medio": [
    { $match: { "payments.paid_ts": { $gte: corteQ3 } } },   // filtro previo: permite usar el índice
    { $unwind: "$payments" },
    { $match: { "payments.paid_ts": { $gte: corteQ3 } } },   // filtro exacto por pago
    { $group: { _id: { region: "$store.region", method: "$payments.method" }, pagos: { $sum: 1 }, monto: { $sum: "$payments.amount" } } },
    { $sort: { monto: -1 } }
  ]
};

// Utilidades de medición
function buscar(obj, clave) {
  if (obj === null || typeof obj !== "object") return undefined;
  if (clave in obj) return obj[clave];
  for (const k of Object.keys(obj)) { const r = buscar(obj[k], clave); if (r !== undefined) return r; }
  return undefined;
}
function medir(nombre, pipeline) {
  const ex = db.orders.explain("executionStats").aggregate(pipeline);
  const plan = JSON.stringify(buscar(ex, "winningPlan") || {});
  const es = buscar(ex, "executionStats") || {};
  const tiempos = [];
  for (let i = 0; i < 3; i++) {                     // 3 corridas, como en la EP2
    const t0 = Date.now(); db.orders.aggregate(pipeline).toArray(); tiempos.push(Date.now() - t0);
  }
  tiempos.sort((a, b) => a - b);
  return { consulta: nombre,
           plan: plan.includes("IXSCAN") ? "IXSCAN" : (plan.includes("COLLSCAN") ? "COLLSCAN" : "?"),
           docs_examinados: es.totalDocsExamined, claves_examinadas: es.totalKeysExamined,
           ms_corridas: tiempos.join("/"), ms_mediana: tiempos[1] };
}
function imprimir(titulo, filas) {
  print("--- " + titulo + " ---");
  print("consulta".padEnd(24) + "plan".padEnd(10) + "docs_exam".padEnd(11) + "claves_exam".padEnd(13) + "ms (3 corridas)  mediana");
  filas.forEach(f => print(f.consulta.padEnd(24) + f.plan.padEnd(10) + String(f.docs_examinados).padEnd(11)
                           + String(f.claves_examinadas).padEnd(13) + f.ms_corridas.padEnd(17) + f.ms_mediana));
}

// Estado inicial: eliminar índices de este script si existen (permite repetir)
["idx_ord_ts_status", "idx_ord_status_segment", "idx_ord_pay_paid_ts"].forEach(n => {
  try { db.orders.dropIndex(n); } catch (e) { /* no existía */ }
});
print("índices de orders ANTES: " + db.orders.getIndexes().map(i => i.name).join(", "));

// ANTES
const antes = Object.keys(Q).map(k => medir(k, Q[k]));
imprimir("ANTES (sin índices de la EP2)", antes);

// Crear índices equivalentes
db.orders.createIndex({ order_ts: 1, status: 1 },            { name: "idx_ord_ts_status" });
db.orders.createIndex({ status: 1, "customer.segment": 1 },  { name: "idx_ord_status_segment" });
db.orders.createIndex({ "payments.paid_ts": 1 },             { name: "idx_ord_pay_paid_ts" });
print("índices de orders DESPUÉS: " + db.orders.getIndexes().map(i => i.name).join(", "));

// DESPUÉS
const despues = Object.keys(Q).map(k => medir(k, Q[k]));
imprimir("DESPUÉS (con índices equivalentes)", despues);

// Costo en espacio de los índices
print("--- tamaño de índices en orders (bytes) ---");
const st = db.orders.stats();
Object.keys(st.indexSizes).forEach(n => print(n.padEnd(26) + st.indexSizes[n]));

print("fin indices: " + new Date().toISOString());
