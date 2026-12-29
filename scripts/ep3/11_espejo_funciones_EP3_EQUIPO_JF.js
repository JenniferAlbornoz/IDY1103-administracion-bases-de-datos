// ==================================================================
// EP3 · IDY1103 · Equipo JF · Script 11 (v7): funciones del servidor espejo y simulación del DRP
// mongosh conectado a rs_ep3: load("ruta/11_espejo_funciones_EP3_EQUIPO_JF.js") y luego menu()
// Detalle: README_scripts_EP3_EQUIPO_JF.txt
// ==================================================================

var fs = require("fs");
var cp = require("child_process");
var crypto = require("crypto");
var path = require("path");
var os = require("os");

var CFG = {
  MONGOD: "C:\\Program Files\\MongoDB\\Server\\8.0\\bin\\mongod.exe",
  TOOLS: "C:\\Program Files\\MongoDB\\Tools\\100\\bin\\",
  HOSTS: "localhost:27020,localhost:27018,localhost:27019",
  NODOS: [ { n: "n1", port: 27020 }, { n: "n2", port: 27018 }, { n: "n3", port: 27019 } ],
  BASE: "C:\\ep3_rs",
  DRP: "C:\\ep3_drp",
  REC_PORT: 27021,
  REC_DIR: "C:\\ep3_rs\\recuperacion",
  DB: "db_ep3_equipo_jf",
  ESTADO: "C:\\ep3_drp\\estado_drp.json"
};
CFG.RS_URI = "mongodb://" + CFG.HOSTS + "/?replicaSet=rs_ep3&authSource=admin";

// ---------------- utilidades ----------------
function iso(d) {
  d = d || new Date();
  var off = -d.getTimezoneOffset(), s = off >= 0 ? "+" : "-";
  var p = function (n) { return String(Math.floor(Math.abs(n))).padStart(2, "0"); };
  var l = new Date(d.getTime() + off * 60000);
  return l.toISOString().replace("Z", "").slice(0, 23) + s + p(off / 60) + ":" + p(off % 60);
}
function hora(d) { return iso(d).slice(11, 23); }
function sello() { return iso().slice(0, 19).replace(/[-:]/g, "").replace("T", "_"); }
function linea() { print("------------------------------------------------------------------"); }
function titulo(t) { print(""); print("=================================================================="); print(" " + t); print("=================================================================="); }
function tsObj(ts) { return { t: (ts.t !== undefined ? ts.t : ts.getHighBits()), i: (ts.i !== undefined ? ts.i : ts.getLowBits()) }; }
function tsDe(o) { return Timestamp({ t: o.t, i: o.i }); }
function sha256(file) { return crypto.createHash("sha256").update(fs.readFileSync(file)).digest("hex"); }
// Al PEGAR en Windows Terminal llegan marcas invisibles de "pegado"
// (ESC[200~ ... ESC[201~): se quitan para que pegar y escribir den lo mismo.
function limpiarClave(p) { return String(p).replace(/\x1b\[20[01]~/g, "").replace(/[\r\n\t]/g, "").trim(); }
function claveValida(p) { return /^[\x21-\x7E]+$/.test(p); }
function claveAzar() { return crypto.randomBytes(18).toString("base64").replace(/[^A-Za-z0-9]/g, "x"); }

function cargarEstado() {
  try { return JSON.parse(fs.readFileSync(CFG.ESTADO, "utf8")); }
  catch (e) { return { eventos: [], backups: [], ventas: [], post_failover_ids: [] }; }
}
function guardarEstado() {
  fs.mkdirSync(CFG.DRP, { recursive: true });
  fs.writeFileSync(CFG.ESTADO, JSON.stringify(EST, null, 2));
}
var EST = cargarEstado();
var SES = (typeof SES !== "undefined" && SES) ? SES : { admin: null, cred: {} };

function evento(clave, simulada, detalle) {
  var e = { clave: clave, hora_real: iso(), hora_simulada: simulada, detalle: detalle };
  EST.eventos.push(e); guardarEstado();
  print("[EVENTO] " + simulada + "  (real " + e.hora_real.slice(11, 23) + ")  " + detalle);
  return e;
}

function clave(usuario) {
  var p = (usuario === "ep3_admin_local") ? SES.admin : SES.cred[usuario];
  if (!p) throw new Error("No hay credencial en esta sesión para " + usuario + ". Ejecuta conectarAdmin().");
  return p;
}
function conexion(usuario) {
  return new Mongo("mongodb://" + encodeURIComponent(usuario) + ":" + encodeURIComponent(clave(usuario)) +
                   "@" + CFG.HOSTS + "/?replicaSet=rs_ep3&authSource=admin&serverSelectionTimeoutMS=15000");
}
function nodoDirecto(port, usuario) {
  var u = usuario ? encodeURIComponent(usuario) + ":" + encodeURIComponent(clave(usuario)) + "@" : "";
  return new Mongo("mongodb://" + u + "localhost:" + port + "/?directConnection=true&serverSelectionTimeoutMS=1500" +
                   "&connectTimeoutMS=1500&readPreference=secondaryPreferred" + (usuario ? "&authSource=admin" : ""));
}
function ultimoTs() {
  var e = db.getSiblingDB("local").oplog.rs.find({}, { ts: 1 }).sort({ $natural: -1 }).limit(1).next();
  return tsObj(e.ts);
}
function herramienta(nombre, args, usuario) {
  var cfgFile = null;
  if (usuario) {
    cfgFile = path.join(os.tmpdir(), "ep3_cfg_" + crypto.randomBytes(6).toString("hex") + ".yaml");
    fs.writeFileSync(cfgFile, "password: '" + clave(usuario).replace(/'/g, "''") + "'\n");
    args = args.concat(["--username", usuario, "--config", cfgFile]);
  }
  try {
    cp.execFileSync(CFG.TOOLS + nombre + ".exe", args, { stdio: ["ignore", "inherit", "inherit"] });
  } finally {
    if (cfgFile && fs.existsSync(cfgFile)) fs.unlinkSync(cfgFile);
  }
}

// ---------------- 1. seguridad ----------------
var ROLES = {
  rol_propietario: {
    privileges: [],
    roles: [ { role: "readWrite", db: CFG.DB }, { role: "dbAdmin", db: CFG.DB } ]
  },
  rol_auditor: {
    privileges: [
      { resource: { db: CFG.DB, collection: "system.profile" }, actions: ["find"] },
      { resource: { db: "admin", collection: "system.profile" }, actions: ["find"] },
      { resource: { db: "local", collection: "oplog.rs" }, actions: ["find"] },
      { resource: { db: "admin", collection: "" }, actions: ["viewUser", "viewRole"] },
      { resource: { cluster: true }, actions: ["replSetGetStatus", "serverStatus"] }
    ],
    roles: [ { role: "read", db: CFG.DB } ]
  },
  rol_ejecutante: {
    privileges: [
      { resource: { db: CFG.DB, collection: "orders" }, actions: ["find", "insert", "update"] },
      { resource: { db: CFG.DB, collection: "customers" }, actions: ["find"] },
      { resource: { db: CFG.DB, collection: "products" }, actions: ["find"] },
      { resource: { db: CFG.DB, collection: "stores" }, actions: ["find"] }
    ],
    roles: []
  }
};
var USUARIOS = [
  { user: "jalbornoz_propietaria", roles: [{ role: "rol_propietario", db: "admin" }], data: { persona: "Jennifer Albornoz", funcion: "propietaria de los datos" } },
  { user: "auditor_local", roles: [{ role: "rol_auditor", db: "admin" }], data: { persona: "funcion auditora (en Atlas: Francisca Blanchard)", funcion: "auditor" } },
  { user: "app_ventas", roles: [{ role: "rol_ejecutante", db: "admin" }], data: { persona: "aplicacion de ventas (simulada)", funcion: "ejecutante" } },
  { user: "soporte_externo", roles: [{ role: "rol_ejecutante", db: "admin" }], data: { persona: "proveedor de soporte (simulado)", funcion: "ejecutante" } },
  { user: "dba_turno", roles: [{ role: "userAdminAnyDatabase", db: "admin" }], data: { persona: "DBA de turno (simulado)", funcion: "administra usuarios" } },
  { user: "ep3_backup", roles: [{ role: "backup", db: "admin" }, { role: "restore", db: "admin" }], data: { persona: "proceso de respaldo", funcion: "respaldo" } }
];

function paso1_crearAdmin() {
  titulo("PASO 1 - Seguridad del espejo (excepción localhost: primer usuario)");
  print("Crea la contraseña de ep3_admin_local (mín. 12 caracteres). Guárdala en tu gestor.");
  var p1 = limpiarClave(passwordPrompt());
  print("Repite la contraseña:");
  var p2 = limpiarClave(passwordPrompt());
  if (!claveValida(p1)) {
    print("[FALLA] la contraseña tiene caracteres no permitidos (no se muestra la contraseña):");
    for (var q = 0; q < p1.length; q++) {
      var cc = p1.charCodeAt(q);
      if (cc < 0x21 || cc > 0x7E) print("   posición " + (q + 1) + " de " + p1.length + ": código U+" + cc.toString(16).toUpperCase().padStart(4, "0") +
        (cc === 0x20 ? " (espacio)" : (cc === 0xA0 ? " (espacio especial)" : (cc > 0x7E ? " (ñ, tilde u otro símbolo especial)" : " (carácter invisible)"))));
    }
    print("Usa solo letras sin tilde, números y símbolos simples. Vuelve a ejecutar paso1_crearAdmin()");
    return;
  }
  if (p1 !== p2) { print("[FALLA] las contraseñas no coinciden. Vuelve a ejecutar paso1_crearAdmin()"); return; }
  if (p1.length < 12) { print("[FALLA] mínimo 12 caracteres. Vuelve a ejecutar paso1_crearAdmin()"); return; }
  var adm = db.getSiblingDB("admin");
  adm.createUser({ user: "ep3_admin_local", pwd: p1, roles: [{ role: "root", db: "admin" }],
                   customData: { persona: "Jennifer Albornoz", funcion: "DBA / cuenta de emergencia del espejo", creado: iso() } });
  adm.auth("ep3_admin_local", p1);
  SES.admin = p1;
  print("[OK] ep3_admin_local creado y autenticado (" + hora() + ")");
  crearRolesYUsuarios();
}

function conectarAdmin() {
  print("Contraseña de ep3_admin_local:");
  var p = limpiarClave(passwordPrompt());
  db.getSiblingDB("admin").auth("ep3_admin_local", p);
  SES.admin = p;
  print("[OK] autenticada como ep3_admin_local (" + hora() + ")");
  regenerarCredenciales();
}

function crearRolesYUsuarios() {
  var adm = db.getSiblingDB("admin");
  linea(); print("Roles personalizados (definidos en admin):");
  Object.keys(ROLES).forEach(function (r) {
    if (adm.getRole(r)) adm.updateRole(r, ROLES[r]);
    else adm.createRole({ role: r, privileges: ROLES[r].privileges, roles: ROLES[r].roles });
    print("  [OK] " + r);
  });
  linea(); print("Usuarios (clave al azar, solo en memoria de esta sesión):");
  USUARIOS.forEach(function (u) {
    var p = claveAzar();
    var data = Object.assign({ creado: iso() }, u.data);
    if (adm.getUser(u.user)) adm.updateUser(u.user, { pwd: p, roles: u.roles, customData: data });
    else adm.createUser({ user: u.user, pwd: p, roles: u.roles, customData: data });
    SES.cred[u.user] = p;
    print("  [OK] " + u.user.padEnd(22) + u.roles.map(function (x) { return x.role; }).join(", "));
  });
  evento("seguridad_espejo", "08:30", "roles y usuarios del espejo creados");
}

function regenerarCredenciales() {
  var adm = db.getSiblingDB("admin");
  USUARIOS.forEach(function (u) {
    if (adm.getUser(u.user)) { var p = claveAzar(); adm.changeUserPassword(u.user, p); SES.cred[u.user] = p; }
  });
  print("[OK] claves de sesión regeneradas para las cuentas de servicio y de prueba");
}

function verUsuarios() {
  titulo("Usuarios y roles del espejo");
  db.getSiblingDB("admin").getUsers().forEach(function (u) {
    print("  " + u.user.padEnd(22) + u.roles.map(function (r) { return r.role + "@" + r.db; }).join(", "));
  });
}

// ---------------- 2. carga ----------------
var ESPERADO = { orders: 17194, cuarentena: 2806, customers: 5000, products: 2000, stores: 20,
  raw_orders: 20000, raw_order_items: 100000, raw_payments: 15000, raw_customers: 5000, raw_products: 2000, raw_stores: 20 };

function paso2_verificarCarga() {
  titulo("PASO 2 - Verificación de la carga del espejo");
  var d = db.getSiblingDB(CFG.DB), ok = 0, mal = 0;
  Object.keys(ESPERADO).sort().forEach(function (c) {
    var n = d.getCollection(c).countDocuments({});
    var bien = n === ESPERADO[c]; bien ? ok++ : mal++;
    print("  " + (bien ? "[OK]   " : "[FALLA]") + " " + c.padEnd(18) + String(n).padStart(7) + "   (esperado " + ESPERADO[c] + ")");
  });
  var s = d.orders.aggregate([{ $group: { _id: null, v: { $sum: "$total_amount" } } }]).next().v.toString();
  print("  orders.total_amount = " + s + "   (Atlas: 6624950592.55)");
  print("resultado: " + ok + " OK, " + mal + " con diferencias");
  evento("carga_espejo", "08:45", "espejo cargado y verificado: " + ok + " OK, " + mal + " diferencias");
}

// ---------------- 3. auditoría ----------------
function paso3_activarAuditoria() {
  titulo("PASO 3 - Auditoría: profiler nivel 2 en los 3 nodos");
  CFG.NODOS.forEach(function (nd) {
    try {
      var m = nodoDirecto(nd.port, "ep3_admin_local");
      [CFG.DB, "admin"].forEach(function (b) { m.getDB(b).setProfilingLevel(2); });
      var st = m.getDB(CFG.DB).getProfilingStatus();
      var rol = m.getDB("admin").runCommand({ hello: 1 }).isWritablePrimary ? "PRIMARY  " : "SECONDARY";
      print("  [OK] " + nd.n + " " + nd.port + " " + rol + " profiler nivel " + st.was + " (" + CFG.DB + " y admin)");
      m.close();
    } catch (e) { print("  [FALLA] " + nd.n + " " + nd.port + ": " + e.message); }
  });
  evento("auditoria_activada", "08:55", "profiler nivel 2 activo en n1, n2, n3");
}

// ---------------- 4/5. respaldos del DRP ----------------
function paso4_backupCompleto(simulada) {
  simulada = simulada || "09:00";
  titulo("PASO 4 - Respaldo COMPLETO del espejo (" + simulada + ")");
  var marca = ultimoTs();
  var file = path.join(CFG.DRP, "drp_full_" + sello() + ".archive.gz");
  fs.mkdirSync(CFG.DRP, { recursive: true });
  print("marca oplog antes del respaldo: Timestamp(" + marca.t + ", " + marca.i + ")");
  herramienta("mongodump", ["--uri", CFG.RS_URI, "--oplog", "--archive=" + file, "--gzip"], "ep3_backup");
  var b = { tipo: "completo", etiqueta: simulada, archivo: file, desde: null, hasta: marca, hora: iso(),
            bytes: fs.statSync(file).size, sha256: sha256(file) };
  EST.backups.push(b); EST.marca = marca; guardarEstado();
  print("archivo: " + file); print("tamaño : " + b.bytes + " bytes"); print("SHA-256: " + b.sha256);
  evento("backup_completo", simulada, "respaldo completo con --oplog");
}

function paso5_incremental(simulada) {
  titulo("PASO 5 - Respaldo INCREMENTAL del oplog (" + simulada + ")");
  if (!EST.marca) { print("[FALLA] primero ejecuta paso4_backupCompleto()"); return; }
  var desde = EST.marca, hasta = ultimoTs();
  var filtro = { ts: { $gt: tsDe(desde), $lte: tsDe(hasta) } };
  var oplog = db.getSiblingDB("local").oplog.rs;
  var porTipo = oplog.aggregate([{ $match: filtro }, { $group: { _id: "$op", n: { $sum: 1 } } }]).toArray();
  var nombre = "drp_incr_" + simulada.replace(/[^0-9A-Za-z]/g, "") + "_" + sello();
  var out = path.join(CFG.DRP, nombre);
  var q = path.join(CFG.DRP, nombre + ".query.json");
  fs.writeFileSync(q, JSON.stringify({ ts: { $gt: { $timestamp: desde }, $lte: { $timestamp: hasta } } }));
  print("rango oplog: (" + desde.t + "," + desde.i + ")  ->  (" + hasta.t + "," + hasta.i + "]");
  herramienta("mongodump", ["--uri", CFG.RS_URI, "--db", "local", "--collection", "oplog.rs", "--queryFile=" + q, "--out=" + out], "ep3_backup");
  var bson = path.join(out, "local", "oplog.rs.bson");
  var b = { tipo: "incremental", etiqueta: simulada, archivo: bson, desde: desde, hasta: hasta, hora: iso(),
            bytes: fs.statSync(bson).size, sha256: sha256(bson), operaciones: porTipo };
  EST.backups.push(b); EST.marca = hasta; guardarEstado();
  print("operaciones por tipo (i=insert u=update d=delete c=comando n=no-op):");
  porTipo.forEach(function (x) { print("   " + x._id + " : " + x.n); });
  print("archivo: " + bson); print("tamaño : " + b.bytes + " bytes"); print("SHA-256: " + b.sha256);
  evento("backup_incremental", simulada, "incremental del oplog " + nombre);
}

// ---------------- operación simulada ----------------
function simularVentas(n, simulada) {
  titulo("Ventas simuladas: " + n + " pedidos nuevos (" + simulada + ") como app_ventas");
  var m = conexion("app_ventas"), o = m.getDB(CFG.DB).orders;
  var plantillas = o.find({ status: "PAID" }).limit(50).toArray();
  // Ventas nuevas desde el 100001: así no chocan con los order_id 1..20000
  // de Oracle (algunos están en cuarentena, no en orders).
  var maxId = Math.max(Number(o.find({}, { _id: 1 }).sort({ _id: -1 }).limit(1).next()._id), 100000);
  var docs = [];
  for (var k = 0; k < n; k++) {
    var t = plantillas[(k * 7) % plantillas.length];
    var ahora = new Date();
    var d = Object.assign({}, t, { _id: NumberInt(Number(maxId) + 1 + k), order_ts: ahora, status: "PAID",
      venta_simulada: simulada, creado_por: "app_ventas" });
    d.payments = (t.payments || []).map(function (p) { return Object.assign({}, p, { paid_ts: ahora }); });
    docs.push(d);
  }
  o.insertMany(docs, { writeConcern: { w: "majority" } });
  o.updateOne({ _id: docs[0]._id }, { $set: { status: "SHIPPED" } }, { writeConcern: { w: "majority" } });
  var ids = docs.map(function (d) { return d._id; });
  EST.ventas.push({ etiqueta: simulada, hora: iso(), ids: ids }); guardarEstado();
  print("[OK] insertados _id " + ids[0] + " a " + ids[ids.length - 1] + " (1 actualizado a SHIPPED)");
  print("orders ahora: " + o.countDocuments({}));
  m.close();
  evento("ventas", simulada, n + " ventas registradas por app_ventas");
}

// ---------------- incidente ----------------
function paso6_privilegioIndebido(simulada) {
  simulada = simulada || "13:58";
  titulo("PASO 6 - " + simulada + " dba_turno otorga readWrite a soporte_externo SIN aprobación");
  var m = conexion("dba_turno");
  m.getDB("admin").grantRolesToUser("soporte_externo", [{ role: "readWrite", db: CFG.DB }], { w: "majority" });
  var u = db.getSiblingDB("admin").getUser("soporte_externo");
  print("roles de soporte_externo ahora: " + u.roles.map(function (r) { return r.role + "@" + r.db; }).join(", "));
  m.close();
  evento("privilegio_indebido", simulada, "dba_turno otorga readWrite@" + CFG.DB + " a soporte_externo sin aprobación de la propietaria");
}

function paso7_borradoIndebido(region, simulada) {
  region = region || "Maule"; simulada = simulada || "14:05";
  titulo("PASO 7 - " + simulada + " soporte_externo BORRA los pedidos de la región " + region);
  var antesTotal = db.getSiblingDB(CFG.DB).orders.countDocuments({});
  var tsAntes = ultimoTs();
  var m = conexion("soporte_externo"), o = m.getDB(CFG.DB).orders;
  var aBorrar = o.countDocuments({ "store.region": region });
  var r = o.deleteMany({ "store.region": region });
  var despues = db.getSiblingDB(CFG.DB).orders.countDocuments({});
  m.close();
  EST.incidente = { hora: iso(), simulada: simulada, region: region, antes_total: antesTotal, a_borrar: aBorrar,
                    borrados: r.deletedCount, despues_total: despues, ts_antes: tsAntes };
  guardarEstado();
  print("orders antes : " + antesTotal);
  print("borrados     : " + r.deletedCount + "  (region " + region + ")");
  print("orders después: " + despues);
  evento("borrado_indebido", simulada, "soporte_externo elimina " + r.deletedCount + " pedidos de " + region);
}

function paso8_caidaPrimario(simulada) {
  simulada = simulada || "14:06";
  titulo("PASO 8 - " + simulada + " pérdida de conectividad del nodo PRIMARIO (caída abrupta)");
  var h = db.hello(), prim = h.primary, port = parseInt(prim.split(":")[1], 10);
  var pid = String(db.serverStatus().pid);
  var nodo = CFG.NODOS.filter(function (x) { return x.port === port; })[0];
  print("primario actual: " + prim + " (" + nodo.n + ")  PID " + pid);
  print("");
  print(">>> En el CMD ejecuta AHORA:   echo %time% & taskkill /F /PID " + pid);
  print(">>> Esta ventana queda vigilando (máx. 3 min) y mide el failover.");
  var mp = nodoDirecto(port), otros = CFG.NODOS.filter(function (x) { return x.port !== port; });
  var mo = otros.map(function (x) { return { nd: x, m: nodoDirecto(x.port) }; });
  var t0 = null, t1 = null, nuevo = null, inicio = Date.now();
  while (Date.now() - inicio < 180000) {
    if (!t0) {
      try { mp.getDB("admin").runCommand({ hello: 1 }); }
      catch (e) { t0 = new Date(); print("[T0] el primario dejó de responder: " + hora(t0)); }
    } else {
      mo.forEach(function (x) {
        if (t1) return;
        try { var hh = x.m.getDB("admin").runCommand({ hello: 1 }); if (hh.isWritablePrimary) { t1 = new Date(); nuevo = x.nd; } }
        catch (e) { }
      });
      if (t1) break;
    }
    sleep(200);
  }
  if (!t0) { print("[FALLA] el primario no cayó en 3 minutos. Vuelve a ejecutar paso8_caidaPrimario()"); return; }
  if (!t1) { print("[FALLA] no hubo nuevo primario en 3 minutos"); return; }
  var ms = t1 - t0;
  print("[T1] nuevo primario: " + nuevo.n + " localhost:" + nuevo.port + " a las " + hora(t1));
  print("FAILOVER medido: " + ms + " ms (" + (ms / 1000).toFixed(1) + " s)");
  var log = ultimaLinea(nuevo.n, "Election succeeded");
  if (log) print("log de " + nuevo.n + ": " + log.t + "  \"" + log.msg + "\"");
  EST.caida = { nodo: nodo.n, port: port, pid: pid, t0: iso(t0), t1: iso(t1), nuevo: nuevo.n, failover_ms: ms };
  guardarEstado();
  evento("caida_primario", simulada, nodo.n + " (" + port + ") cae; nuevo primario " + nuevo.n + " en " + ms + " ms");
  print("");
  print("Para reincorporar el nodo caído más tarde:  10_espejo_iniciar_nodos_EP3_EQUIPO_JF.bat " + nodo.n);
}

function ultimaLinea(n, texto) {
  try {
    var lineas = fs.readFileSync(path.join(CFG.BASE, n, "mongod.log"), "utf8").split("\n");
    for (var k = lineas.length - 1; k >= 0; k--) {
      if (lineas[k].indexOf(texto) >= 0) { var j = JSON.parse(lineas[k]); return { t: j.t["$date"], msg: j.msg }; }
    }
  } catch (e) { }
  return null;
}

// ---------------- estado de la réplica (corrección del BSONError) ----------------
function estadoReplica() {
  titulo("Estado de la réplica nodo por nodo (sin rs.status)");
  CFG.NODOS.forEach(function (nd) {
    try {
      var m = nodoDirecto(nd.port), h = m.getDB("admin").runCommand({ hello: 1 });
      var est = h.isWritablePrimary ? "PRIMARY  " : (h.secondary ? "SECONDARY" : "OTRO     ");
      var lw = h.lastWrite ? iso(h.lastWrite.lastWriteDate) : "-";
      print("  " + nd.n + " localhost:" + nd.port + "  " + est + "  última escritura " + lw);
      m.close();
    } catch (e) { print("  " + nd.n + " localhost:" + nd.port + "  SIN CONEXIÓN (" + e.name + ")"); }
  });
}

function probarRsStatus() {
  titulo("Prueba del BSONError de rs.status() con un nodo caído");
  print("1) rs.status() normal:");
  try { var s = rs.status(); print("   [OK] funcionó: " + s.members.length + " miembros"); }
  catch (e) { print("   [ERROR] " + e.name + ": " + e.message); }
  print("2) misma consulta con enableUtf8Validation=false:");
  try {
    var m = new Mongo("mongodb://" + encodeURIComponent("ep3_admin_local") + ":" + encodeURIComponent(clave("ep3_admin_local")) +
                      "@" + CFG.HOSTS + "/?replicaSet=rs_ep3&authSource=admin&enableUtf8Validation=false");
    var r = m.getDB("admin").runCommand({ replSetGetStatus: 1 });
    r.members.forEach(function (x) {
      print("   " + x.name.padEnd(16) + " " + x.stateStr.padEnd(26) + " health " + x.health +
            (x.lastHeartbeatMessage ? "  msg: " + x.lastHeartbeatMessage.slice(0, 60) : ""));
    });
    print("   [OK] estado leído sin validar UTF-8");
    m.close();
  } catch (e) { print("   [ERROR] " + e.name + ": " + e.message); print("   -> usar estadoReplica() como alternativa"); }
  print("3) alternativa propia:"); estadoReplica();
}

// ---------------- después de la caída ----------------
function paso9_escrituraPostFailover(simulada) {
  simulada = simulada || "14:06";
  titulo("PASO 9 - Escritura después del failover y lectura en cada nodo");
  var m = conexion("app_ventas"), o = m.getDB(CFG.DB).orders;
  var plantilla = o.find({ status: "PAID" }).limit(1).next();
  var maxId = Math.max(Number(o.find({}, { _id: 1 }).sort({ _id: -1 }).limit(1).next()._id), 100000);
  var doc = Object.assign({}, plantilla, { _id: NumberInt(Number(maxId) + 1), order_ts: new Date(), status: "PAID",
    venta_simulada: simulada + " post-failover", creado_por: "app_ventas" });
  var t = new Date();
  o.insertOne(doc, { writeConcern: { w: "majority", wtimeout: 10000 } });
  print("[OK] insertado _id " + doc._id + " con writeConcern majority en el nuevo primario (" + hora(t) + ")");
  m.close();
  EST.post_failover_ids.push(doc._id); guardarEstado();
  leerEnNodos(doc._id);
  evento("escritura_post_failover", simulada, "venta _id " + doc._id + " confirmada por mayoría");
}

function leerEnNodos(id) {
  print("lectura del _id " + id + " en cada nodo:");
  CFG.NODOS.forEach(function (nd) {
    try {
      var m = nodoDirecto(nd.port, "auditor_local");
      var d = m.getDB(CFG.DB).orders.findOne({ _id: id });
      var h = m.getDB("admin").runCommand({ hello: 1 });
      print("  " + nd.n + " " + nd.port + " " + (h.isWritablePrimary ? "PRIMARY  " : "SECONDARY") + "  " + (d ? "PRESENTE" : "AUSENTE"));
      m.close();
    } catch (e) { print("  " + nd.n + " " + nd.port + " SIN CONEXIÓN (nodo caído)"); }
  });
}

function verificarPostFailover() {
  titulo("Verificación: escrituras post-failover en los 3 nodos");
  (EST.post_failover_ids || []).forEach(function (id) { leerEnNodos(id); });
}

// ---------------- detección y auditoría ----------------
function borradosEnOplog(conn) {
  if (typeof conn.getDB !== "function") conn = conn.getMongo();   // acepta db o Mongo
  var ns = CFG.DB + ".orders";
  var q = { ts: { $gt: tsDe(EST.incidente.ts_antes) },
            $or: [ { op: "d", ns: ns }, { op: "c", "o.applyOps": { $elemMatch: { op: "d", ns: ns } } } ] };
  var r = { ids: [], primero: null, ultimo: null, entradas: 0 };
  conn.getDB("local").oplog.rs.find(q).sort({ $natural: 1 }).forEach(function (e) {
    r.entradas++; if (!r.primero) r.primero = e; r.ultimo = e;
    if (e.op === "d") r.ids.push(e.o._id);
    else e.o.applyOps.forEach(function (x) { if (x.op === "d" && x.ns === ns) r.ids.push(x.o._id); });
  });
  return r;
}

function paso10_auditoria(simulada) {
  simulada = simulada || "14:08";
  titulo("PASO 10 - Auditoría del incidente como auditor_local (" + simulada + ")");
  if (!EST.incidente) { print("[FALLA] no hay incidente registrado"); return; }
  var m = conexion("auditor_local");
  print("[A] QUÉ y CUÁNDO (oplog, replicado en todos los nodos):");
  var b = borradosEnOplog(m);
  print("    entradas de borrado: " + b.entradas + "   documentos borrados: " + b.ids.length);
  if (b.primero) print("    primer borrado: " + iso(b.primero.wall) + "   Timestamp(" + tsObj(b.primero.ts).t + ", " + tsObj(b.primero.ts).i + ")");
  if (b.ultimo) print("    último borrado: " + iso(b.ultimo.wall));
  print("    (el oplog NO guarda el usuario)");
  print("[B] PERMISOS actuales de soporte_externo:");
  var u = m.getDB("admin").getUser("soporte_externo");
  print("    " + u.roles.map(function (r) { return r.role + "@" + r.db; }).join(", "));
  m.close();
  print("[C] QUIÉN (profiler de cada nodo, no se replica):");
  CFG.NODOS.forEach(function (nd) {
    try {
      var c = nodoDirecto(nd.port, "auditor_local");
      var del = c.getDB(CFG.DB).system.profile.find({ op: "remove", ns: CFG.DB + ".orders" }).sort({ ts: -1 }).limit(3).toArray();
      var gr = c.getDB("admin").system.profile.find({ "command.grantRolesToUser": { $exists: true } }).sort({ ts: -1 }).limit(3).toArray();
      print("    " + nd.n + " " + nd.port + ": " + del.length + " borrado(s) y " + gr.length + " cambio(s) de permisos registrados");
      gr.forEach(function (x) { print("      " + iso(x.ts) + "  usuario " + x.user + "  grantRolesToUser " + x.command.grantRolesToUser + " " + JSON.stringify(x.command.roles)); });
      del.forEach(function (x) { print("      " + iso(x.ts) + "  usuario " + x.user + "  remove " + JSON.stringify(x.command ? x.command.q : x.query) + "  ndeleted " + x.ndeleted); });
      c.close();
    } catch (e) { print("    " + nd.n + " " + nd.port + ": REGISTRO NO DISPONIBLE (nodo caído) -> revisar al reincorporarlo"); }
  });
  evento("auditoria_incidente", simulada, "auditoría: " + b.ids.length + " pedidos borrados en el oplog");
}

function paso11_contencion(simulada) {
  simulada = simulada || "14:09";
  titulo("PASO 11 - Contención: se retira el privilegio indebido (" + simulada + ")");
  var adm = db.getSiblingDB("admin");
  adm.revokeRolesFromUser("soporte_externo", [{ role: "readWrite", db: CFG.DB }], { w: "majority" });
  var p = claveAzar(); adm.changeUserPassword("soporte_externo", p); SES.cred["soporte_externo"] = p;
  var u = adm.getUser("soporte_externo");
  print("[OK] roles de soporte_externo: " + u.roles.map(function (r) { return r.role + "@" + r.db; }).join(", ") + "  (clave cambiada)");
  evento("contencion", simulada, "readWrite revocado y clave de soporte_externo cambiada");
}

// ---------------- recuperación punto en el tiempo ----------------
function recuperacionArriba() {
  try { var m = new Mongo("mongodb://localhost:" + CFG.REC_PORT + "/?directConnection=true&serverSelectionTimeoutMS=1000");
        m.getDB("admin").runCommand({ ping: 1 }); return m; } catch (e) { return null; }
}

function paso12_recuperar(simulada, opciones) {
  simulada = simulada || "14:10"; opciones = opciones || {};
  var ensayo = !!opciones.ensayo;
  titulo("PASO 12 - Recuperación punto en el tiempo hasta 1 operación antes del borrado" + (ensayo ? "  [ENSAYO: no modifica producción]" : ""));
  if (!EST.incidente) { print("[FALLA] no hay incidente registrado"); return; }
  var pre = verificarPrerrequisitos({ recuperacion: true });
  if (!pre.ok) { print("[DETENIDO] corregir lo marcado como FALLA y volver a ejecutar (runbook: errores conocidos)"); return; }
  var full = pre.full, incr = pre.incr, b = pre.borrados, lim = pre.limite, rec = null;
  if (!ensayo) evento("recuperacion_inicio", simulada, "inicio recuperación; límite Timestamp(" + lim.t + ", " + lim.i + ")");
  try {
    print("[1] instancia de recuperación aislada en localhost:" + CFG.REC_PORT);
    rec = conReintentos("levantar la instancia de recuperación", function () {
      var r0 = recuperacionArriba();
      if (r0) { try { r0.getDB("admin").runCommand({ shutdown: 1, force: true }); } catch (e) { } sleep(3000); }
      fs.rmSync(CFG.REC_DIR, { recursive: true, force: true }); fs.mkdirSync(CFG.REC_DIR, { recursive: true });
      cp.spawn(CFG.MONGOD, ["--port", String(CFG.REC_PORT), "--dbpath", CFG.REC_DIR, "--bind_ip", "localhost",
               "--logpath", path.join(CFG.REC_DIR, "mongod.log")], { detached: true, stdio: "ignore", windowsHide: true }).unref();
      var r = null; for (var k = 0; k < 30 && !r; k++) { sleep(1000); r = recuperacionArriba(); }
      if (!r) throw new Error("la instancia no respondió en 30 s");
      return r;
    }, 2, 3000);
    print("    [OK] levantada");

    print("[2] respaldo completo + su oplog: " + path.basename(full.archivo));
    conReintentos("restaurar el respaldo completo", function () {
      herramienta("mongorestore", ["--host", "localhost:" + CFG.REC_PORT, "--archive=" + full.archivo, "--gzip", "--oplogReplay", "--drop"]);
    }, 3, 5000);

    print("[3] incrementales en orden:");
    for (var j = 0; j < incr.length; j++) {
      var x = incr[j], esUltimo = (j === incr.length - 1);
      var dir = path.join(CFG.DRP, "replay_" + j);
      fs.rmSync(dir, { recursive: true, force: true }); fs.mkdirSync(dir, { recursive: true });
      fs.copyFileSync(x.archivo, path.join(dir, "oplog.bson"));
      var args = ["--host", "localhost:" + CFG.REC_PORT, "--oplogReplay"];
      if (esUltimo) args.push("--oplogLimit=" + lim.t + ":" + lim.i);
      args.push(dir);
      print("    -> " + x.etiqueta + (esUltimo ? "  (se detiene ANTES del borrado)" : ""));
      conReintentos("aplicar el incremental " + x.etiqueta, function () { herramienta("mongorestore", args); }, 3, 5000);
      fs.rmSync(dir, { recursive: true, force: true });
    }

    var rdb = rec.getDB(CFG.DB);
    var nRec = rdb.orders.countDocuments({});
    print("[4] estado recuperado: orders = " + nRec + "  (antes del borrado había " + EST.incidente.antes_total + ")  " +
          (nRec === EST.incidente.antes_total ? "[OK]" : "[REVISAR]"));

    var m = conexion("jalbornoz_propietaria"), o = m.getDB(CFG.DB).orders, ins = 0;
    var faltantes = function () {
      var hay = {}; o.find({ _id: { $in: b.ids } }, { _id: 1 }).forEach(function (d) { hay[String(d._id)] = true; });
      return b.ids.filter(function (id) { return !hay[String(id)]; });
    };
    var faltanAhora = null;
    if (ensayo) {
      faltanAhora = faltantes().length;
      print("[5] ENSAYO: no se reinserta. Documentos borrados que hoy faltan en producción: " + faltanAhora + " de " + b.ids.length);
    } else {
      print("[5] reinserción SOLO de lo borrado, como jalbornoz_propietaria (hasta 3 rondas):");
      for (var ronda = 1; ronda <= 3; ronda++) {
        var falta = faltantes();
        if (falta.length === 0) break;
        var docs = rdb.orders.find({ _id: { $in: falta } }).toArray();
        print("    ronda " + ronda + ": faltan " + falta.length + ", encontrados en la recuperación " + docs.length);
        try { ins += Object.keys(o.insertMany(docs, { ordered: false, writeConcern: { w: "majority" } }).insertedIds).length; }
        catch (e) { ins += (e.result && e.result.insertedCount) || 0; print("    aviso: " + String(e.message).slice(0, 120)); sleep(2000); }
      }
      print("    reinsertados: " + ins + "   pendientes: " + faltantes().length);
    }

    var final = o.countDocuments({});
    var esperado = EST.incidente.antes_total + (EST.post_failover_ids || []).length;
    var region = o.countDocuments({ "store.region": EST.incidente.region });
    var sumP = o.aggregate([{ $match: { "store.region": EST.incidente.region } }, { $group: { _id: null, v: { $sum: "$total_amount" } } }]).toArray();
    var sumR = rdb.orders.aggregate([{ $match: { "store.region": EST.incidente.region } }, { $group: { _id: null, v: { $sum: "$total_amount" } } }]).toArray();
    m.close();
    print("[6] validación de la recuperación:");
    print("    orders = " + final + "   esperado = " + esperado + "  (antes del borrado + escrituras post-failover)  " + (final === esperado ? "[OK]" : "[REVISAR]"));
    print("    región " + EST.incidente.region + ": " + region + " pedidos   (borrados: " + EST.incidente.borrados + ")");
    print("    suma total_amount región: " + (sumP[0] ? sumP[0].v : 0) + "  |  recuperación: " + (sumR[0] ? sumR[0].v : 0));
    var val = validarPostRestauracion();
    if (ensayo) {
      EST.ensayos = EST.ensayos || [];
      EST.ensayos.push({ hora: iso(), recuperado: nRec, faltantes_en_produccion: faltanAhora, validacion_ok: val });
      guardarEstado();
      print("[OK] ensayo terminado: la recuperación funciona de punta a punta sin tocar producción");
    } else {
      EST.recuperacion = { fin: iso(), limite: lim, recuperados: b.ids.length, reinsertados: ins, orders_final: final, esperado: esperado, validacion_ok: val };
      guardarEstado();
      evento("recuperacion_fin", simulada, "datos recuperados y validados: " + ins + " pedidos reinsertados, orders = " + final);
    }
  } catch (e) {
    print("[DETENIDO] " + e.message);
    print("  -> plan B: repetir desde el paso 7 del runbook con otra copia del respaldo; si no hay copia íntegra, cargar el último");
    print("     respaldo cifrado de Atlas (script 12) o aplicar el Plan B de reconstrucción (Sección 10.6). Registrar el RPO real.");
  } finally {
    if (rec) { try { rec.getDB("admin").runCommand({ shutdown: 1 }); } catch (e) { } print("[OK] instancia de recuperación detenida"); }
  }
}

// ---------------- informe de tiempos ----------------
function paso13_tiempos() {
  titulo("PASO 13 - Línea de tiempo y contraste RTO / RPO");
  print("hora simulada | hora real     | evento");
  EST.eventos.forEach(function (e) { print("  " + e.hora_simulada.padEnd(12) + "| " + e.hora_real.slice(11, 23) + "  | " + e.detalle); });
  linea();
  if (EST.caida) print("Failover (servicio vuelve a aceptar escrituras): " + (EST.caida.failover_ms / 1000).toFixed(1) + " s");
  if (EST.incidente && EST.recuperacion) {
    var rto = (new Date(EST.recuperacion.fin) - new Date(EST.incidente.hora)) / 60000;
    print("RTO de datos (borrado -> datos reinsertados y validados): " + rto.toFixed(1) + " min   objetivo 10 min / tolerancia 15 min  " +
          (rto <= 10 ? "[CUMPLE OBJETIVO]" : (rto <= 15 ? "[DENTRO DE TOLERANCIA]" : "[NO CUMPLE]")));
    var perdidos = EST.incidente.borrados - EST.recuperacion.reinsertados;
    print("RPO logrado: " + perdidos + " pedidos perdidos (recuperación hasta la operación anterior al borrado)");
    var previos = EST.backups.filter(function (x) { return new Date(x.hora) < new Date(EST.incidente.hora); }).slice(-1)[0];
    if (previos) {
      var ventana = (new Date(EST.incidente.hora) - new Date(previos.hora)) / 60000;
      print("RPO peor caso (si se perdiera el oplog): desde el último respaldo " + previos.etiqueta + " -> " + ventana.toFixed(1) +
            " min reales; en la operación diseñada el máximo es 10 min (respaldo cada 10 min)");
    }
  }
}

// ---------------- v7: requisitos, reintentos, validación y excepciones ----------------
function conReintentos(nombre, fn, intentos, esperaMs) {
  intentos = intentos || 3; esperaMs = esperaMs || 5000;
  for (var k = 1; k <= intentos; k++) {
    try {
      var r = fn(k);
      if (k > 1) print("    [OK] " + nombre + ": resultó en el intento " + k + " de " + intentos);
      return r;
    } catch (e) {
      print("    [REINTENTO] " + nombre + ": intento " + k + " de " + intentos + " falló (" + String(e.message).split("\n")[0].slice(0, 110) + ")");
      if (k < intentos) sleep(esperaMs);
    }
  }
  throw new Error(nombre + ": se agotaron los " + intentos + " intentos");
}

function puertoOcupado(port) {
  try {
    var lineas = cp.execSync("netstat -ano -p TCP", { encoding: "utf8" }).split(/\r?\n/);
    for (var k = 0; k < lineas.length; k++) {
      var c = lineas[k].trim().split(/\s+/);
      if (c.length >= 5 && /LISTEN|ESCUCH/i.test(c[3]) && /:(\d+)$/.test(c[1]) && c[1].split(":").pop() === String(port)) return c[4];
    }
  } catch (e) { }
  return null;
}

function espacioLibre() {
  try {
    var u = CFG.BASE.slice(0, 1);
    return Number(cp.execSync("powershell -NoProfile -Command \"(Get-PSDrive " + u + ").Free\"", { encoding: "utf8" }).trim());
  } catch (e) { return null; }
}

function verificarPrerrequisitos(opciones) {
  opciones = opciones || {};
  var callado = !!opciones.silencioso, lista = opciones.backups || EST.backups;
  if (!callado) titulo("Requisitos previos de la recuperación");
  var res = { ok: true, problemas: [] };
  function marca(bien, texto, accion) {
    if (!bien) { res.ok = false; res.problemas.push(texto); }
    if (!callado || !bien) print("  " + (bien ? "[OK]    " : "[FALLA] ") + texto + (!bien && accion ? "\n          -> " + accion : ""));
  }
  marca(fs.existsSync(CFG.MONGOD), "mongod.exe disponible", "revisar la instalación de MongoDB Server 8.0");
  marca(fs.existsSync(CFG.TOOLS + "mongorestore.exe"), "mongorestore.exe disponible", "instalar MongoDB Database Tools");
  var prim = null; try { prim = db.hello().primary; } catch (e) { }
  marca(!!prim, "replica set con PRIMARY" + (prim ? " (" + prim + ")" : ""), "esperar el failover o encender los nodos (runbook, paso 3)");
  var full = lista.filter(function (x) { return x.tipo === "completo"; }).slice(-1)[0];
  marca(!!full, "respaldo completo registrado", "ejecutar paso4_backupCompleto()");
  if (!full) return res;
  var existe = fs.existsSync(full.archivo);
  marca(existe, "archivo del completo existe: " + path.basename(full.archivo), "buscar otra copia del respaldo completo");
  if (existe) marca(sha256(full.archivo) === full.sha256, "SHA-256 del completo coincide", "archivo dañado o alterado: no usarlo; usar otra copia o el completo anterior");
  var incr = lista.filter(function (x) { return x.tipo === "incremental" && new Date(x.hora) > new Date(full.hora); });
  var prev = full.hasta;
  incr.forEach(function (x) {
    var ex = fs.existsSync(x.archivo);
    marca(ex, "incremental " + x.etiqueta + " existe", "buscar la copia del incremental; sin él la recuperación llega solo hasta el anterior (anotar el RPO)");
    if (ex) marca(sha256(x.archivo) === x.sha256, "SHA-256 del incremental " + x.etiqueta + " coincide", "archivo dañado: no usarlo");
    var continuo = !!(x.desde && prev && x.desde.t === prev.t && x.desde.i === prev.i);
    marca(continuo, "incremental " + x.etiqueta + " continúa la cadena (sin huecos)", "falta un incremental intermedio: recuperar solo hasta el último continuo y anotar el RPO");
    prev = x.hasta;
  });
  res.full = full; res.incr = incr;
  if (opciones.recuperacion) {
    var bb = borradosEnOplog(db);
    marca(!!bb.primero, "daño ubicado en el oplog (" + bb.ids.length + " documentos)", "revisar la auditoría (paso10)");
    if (bb.primero) {
      var lim = tsObj(bb.primero.ts), u = incr.slice(-1)[0];
      var cubre = !!(u && (u.hasta.t > lim.t || (u.hasta.t === lim.t && u.hasta.i >= lim.i)));
      marca(cubre, "el último incremental cubre el momento del daño", "ejecutar paso5_incremental(\"emergencia\")");
      res.borrados = bb; res.limite = lim;
    }
  }
  var pid = puertoOcupado(CFG.REC_PORT), propia = null;
  if (pid) { propia = recuperacionArriba(); if (propia) { try { propia.close(); } catch (e) { } } }
  marca(!pid || !!propia, "puerto " + CFG.REC_PORT + " disponible" + (pid ? " (en uso por PID " + pid + (propia ? ", instancia de recuperación anterior: se reinicia" : "") + ")" : ""),
        "cerrar el proceso que lo usa: taskkill /PID " + pid);
  var libre = espacioLibre();
  if (libre !== null) marca(libre > 3 * full.bytes, "espacio libre en disco: " + (libre / 1073741824).toFixed(1) + " GB (mínimo 3 veces el completo)", "liberar espacio antes de recuperar");
  if (!callado) print("resultado: " + (res.ok ? "[OK] se puede recuperar" : "[DETENIDO] " + res.problemas.length + " problema(s)"));
  return res;
}

function validarPostRestauracion() {
  titulo("Validación posterior a la restauración (producción: replica set rs_ep3)");
  var d = db.getSiblingDB(CFG.DB), adm = db.getSiblingDB("admin"), ok = 0, mal = 0;
  function control(grupo, texto, bien, detalle) {
    bien ? ok++ : mal++;
    print("  " + (bien ? "[OK]   " : "[FALLA]") + " " + grupo.padEnd(11) + texto + (detalle ? "   (" + detalle + ")" : ""));
  }
  var sanos = 0, prim = 0;
  CFG.NODOS.forEach(function (nd) {
    try { var m = nodoDirecto(nd.port), h = m.getDB("admin").runCommand({ hello: 1 }); sanos++; if (h.isWritablePrimary) prim++; m.close(); } catch (e) { }
  });
  control("réplica", "nodos que responden: " + sanos + " de 3", sanos === 3);
  control("réplica", "PRIMARY único", prim === 1);
  var ventas = [];
  (EST.ventas || []).forEach(function (v) { ventas = ventas.concat(v.ids); });
  ventas = ventas.concat(EST.post_failover_ids || []);
  Object.keys(ESPERADO).sort().forEach(function (c) {
    var esp = ESPERADO[c] + (c === "orders" ? ventas.length : 0), n = d.getCollection(c).countDocuments({});
    control("conteo", c + " = " + n, n === esp, "esperado " + esp);
  });
  var pres = d.orders.countDocuments({ _id: { $in: ventas } });
  control("escrituras", "ventas y escrituras post-failover presentes: " + pres + " de " + ventas.length, pres === ventas.length);
  var sb = d.orders.aggregate([{ $match: { _id: { $nin: ventas } } }, { $group: { _id: null, v: { $sum: "$total_amount" } } }]).toArray();
  var sv = sb[0] ? sb[0].v.toString() : "0";
  control("dinero", "suma de los pedidos originales = " + sv, Math.abs(parseFloat(sv) - 6624950592.55) < 0.005, "carga de Atlas: 6624950592.55");
  if (EST.incidente) {
    var reg = EST.incidente.region;
    var espReg = EST.incidente.a_borrar + d.orders.countDocuments({ _id: { $in: EST.post_failover_ids || [] }, "store.region": reg });
    var nReg = d.orders.countDocuments({ "store.region": reg });
    control("dinero", "pedidos de la región " + reg + " = " + nReg, nReg === espReg, "esperado " + espReg);
  }
  var idx = d.orders.getIndexes().map(function (i) { return i.name; });
  control("índices", "orders: " + idx.sort().join(", "),
          ["_id_", "idx_ord_ts_status", "idx_ord_status_segment", "idx_ord_pay_paid_ts"].every(function (n) { return idx.indexOf(n) >= 0; }));
  [["raw_order_items", "idx_raw_oi_order"], ["raw_payments", "idx_raw_pay_order"]].forEach(function (p) {
    var ix = d.getCollection(p[0]).getIndexes().map(function (i) { return i.name; });
    control("índices", p[0] + ": " + p[1], ix.indexOf(p[1]) >= 0);
  });
  var esperados = USUARIOS.concat([{ user: "ep3_svc_backup", roles: [{ role: "backup", db: "admin" }], opcional: true }]);
  esperados.forEach(function (u) {
    var g = adm.getUser(u.user);
    if (!g && u.opcional) return;
    var act = g ? g.roles.map(function (r) { return r.role + "@" + r.db; }).sort().join(", ") : "(no existe)";
    var esp = u.roles.map(function (r) { return r.role + "@" + r.db; }).sort().join(", ");
    control("permisos", u.user + ": " + act, act === esp, act === esp ? "" : "esperado " + esp);
  });
  var hc = d.getCollection("ep3_healthcheck"), id = "validacion_" + sello(), enNodos = 0;
  hc.insertOne({ _id: id, t: new Date() }, { writeConcern: { w: "majority", wtimeout: 10000 } });
  CFG.NODOS.forEach(function (nd) {
    try {
      var m = nodoDirecto(nd.port, "ep3_admin_local"), visto = false;
      for (var k = 0; k < 10 && !visto; k++) { visto = !!m.getDB(CFG.DB).ep3_healthcheck.findOne({ _id: id }); if (!visto) sleep(300); }
      if (visto) enNodos++; m.close();
    } catch (e) { }
  });
  hc.drop();
  control("escritura", "prueba con writeConcern majority visible en " + enNodos + " de 3 nodos", enNodos === 3);
  var plan = JSON.stringify(d.orders.find({ order_ts: { $gte: new Date("2026-09-17T03:41:12Z") } }).explain("queryPlanner").queryPlanner.winningPlan);
  control("consulta", "filtro por fecha usa índice (IXSCAN)", plan.indexOf("IXSCAN") >= 0);
  linea();
  print("resultado: " + ok + " OK, " + mal + " FALLA  " + (mal === 0 ? "[VALIDADO: se puede reabrir el servicio]" : "[NO REABRIR: revisar las FALLA]"));
  EST.validaciones = EST.validaciones || [];
  EST.validaciones.push({ hora: iso(), ok: ok, falla: mal }); guardarEstado();
  return mal === 0;
}

function pruebaExcepciones(solo) {
  titulo("Prueba de excepciones del procedimiento de recuperación" + (solo ? " (caso " + solo + ")" : ""));
  var full = EST.backups.filter(function (x) { return x.tipo === "completo"; }).slice(-1)[0];
  if (!full) { print("[FALLA] no hay respaldo completo registrado"); return; }
  var dirP = path.join(CFG.DRP, "prueba_excepciones"); fs.mkdirSync(dirP, { recursive: true });
  var copiaLista = function () { return EST.backups.map(function (x) { return Object.assign({}, x); }); };
  var res = [];
  function caso(num, nombre, fn) {
    if (solo && solo !== num) return;
    linea(); print("CASO " + num + ": " + nombre);
    var r; try { r = fn(); } catch (e) { r = { ok: false, detalle: "error no controlado: " + e.message }; }
    res.push({ caso: num, nombre: nombre, ok: r.ok, detalle: r.detalle });
    print("  => " + (r.ok ? "[CONTROLADO] " : "[NO CONTROLADO] ") + r.detalle);
  }
  caso(1, "respaldo completo dañado (copia alterada en 1 byte)", function () {
    var copia = path.join(dirP, "copia_alterada_" + path.basename(full.archivo));
    fs.copyFileSync(full.archivo, copia); fs.appendFileSync(copia, Buffer.from([0]));
    var l = copiaLista(); l.filter(function (x) { return x.tipo === "completo"; }).slice(-1)[0].archivo = copia;
    var r = verificarPrerrequisitos({ backups: l, silencioso: true });
    fs.unlinkSync(copia);
    var det = r.problemas.some(function (p) { return p.indexOf("SHA-256 del completo") >= 0; });
    return { ok: det, detalle: det ? "la huella no coincide: la recuperación no usa ese archivo (el original sigue intacto)" : "no se detectó" };
  });
  caso(2, "falta un respaldo incremental intermedio", function () {
    var l = copiaLista(), k = -1;
    for (var j = 0; j < l.length; j++) if (l[j].tipo === "incremental" && new Date(l[j].hora) > new Date(full.hora)) { k = j; break; }
    if (k < 0) return { ok: false, detalle: "no hay incrementales para la prueba" };
    var quitado = l.splice(k, 1)[0];
    var r = verificarPrerrequisitos({ backups: l, silencioso: true });
    var det = r.problemas.some(function (p) { return p.indexOf("continúa la cadena") >= 0; });
    return { ok: det, detalle: det ? "se detecta el hueco tras quitar el incremental " + quitado.etiqueta + ": no se recupera sobre una cadena incompleta" : "no se detectó" };
  });
  caso(3, "archivo de respaldo inexistente", function () {
    var l = copiaLista(), x = l.filter(function (y) { return y.tipo === "incremental"; }).slice(-1)[0];
    if (!x) return { ok: false, detalle: "no hay incrementales para la prueba" };
    x.archivo = path.join(dirP, "no_existe", "oplog.rs.bson");
    var r = verificarPrerrequisitos({ backups: l, silencioso: true });
    var det = r.problemas.some(function (p) { return p.indexOf(x.etiqueta + " existe") >= 0; });
    return { ok: det, detalle: det ? "se detecta que falta el archivo del incremental " + x.etiqueta : "no se detectó" };
  });
  caso(4, "puerto de recuperación " + CFG.REC_PORT + " ocupado por otro programa", function () {
    var pid = puertoOcupado(CFG.REC_PORT);
    if (!pid) return { ok: false, detalle: "el puerto está libre: ocúpalo en otra ventana y ejecuta pruebaExcepciones(4)" };
    var r = verificarPrerrequisitos({ silencioso: true });
    var det = r.problemas.some(function (p) { return p.indexOf("puerto " + CFG.REC_PORT) >= 0; });
    return { ok: det, detalle: det ? "puerto en uso por PID " + pid + ": la recuperación no se inicia y se indica cómo liberarlo" : "no se detectó" };
  });
  caso(5, "falla transitoria: 2 fallas y luego éxito", function () {
    var n = 0;
    var r = conReintentos("operación de prueba", function () { n++; if (n < 3) throw new Error("falla simulada " + n); return "ok"; }, 3, 1000);
    return { ok: r === "ok" && n === 3, detalle: "se recuperó sola en el intento " + n + " de 3" };
  });
  caso(6, "falla persistente: servidor de destino inexistente (puerto 27099)", function () {
    try {
      conReintentos("restaurar en un servidor inexistente", function () {
        var m = new Mongo("mongodb://localhost:27099/?directConnection=true&serverSelectionTimeoutMS=1500&connectTimeoutMS=1500");
        m.getDB("admin").runCommand({ ping: 1 });
        herramienta("mongorestore", ["--host", "localhost:27099", "--archive=" + full.archivo, "--gzip"]);
      }, 3, 2000);
      return { ok: false, detalle: "no falló" };
    } catch (e) { return { ok: true, detalle: "se detuvo de forma controlada después de 3 intentos y se deriva al plan B" }; }
  });
  linea();
  print("RESUMEN");
  res.forEach(function (r) { print("  caso " + r.caso + "  " + (r.ok ? "[CONTROLADO]   " : "[NO CONTROLADO]") + "  " + r.nombre); });
  EST.pruebas_excepciones = EST.pruebas_excepciones || [];
  EST.pruebas_excepciones.push({ hora: iso(), resultados: res }); guardarEstado();
}

function crearCuentaServicio() {
  titulo("Cuenta de servicio para respaldos automáticos: ep3_svc_backup");
  print("Define la contraseña (mín. 12 caracteres, sin tildes ni espacios):");
  var p1 = limpiarClave(passwordPrompt());
  print("Repite la contraseña:");
  var p2 = limpiarClave(passwordPrompt());
  if (!claveValida(p1) || p1 !== p2 || p1.length < 12) {
    print("[FALLA] contraseña no válida, distinta o con menos de 12 caracteres. Vuelve a ejecutar crearCuentaServicio()"); return;
  }
  var adm = db.getSiblingDB("admin");
  var datos = { persona: "proceso automático de respaldo", funcion: "solo respaldo (tarea programada)", creado: iso() };
  if (adm.getUser("ep3_svc_backup")) adm.updateUser("ep3_svc_backup", { pwd: p1, roles: [{ role: "backup", db: "admin" }], customData: datos });
  else adm.createUser({ user: "ep3_svc_backup", pwd: p1, roles: [{ role: "backup", db: "admin" }], customData: datos });
  var u = adm.getUser("ep3_svc_backup");
  print("[OK] ep3_svc_backup: " + u.roles.map(function (r) { return r.role + "@" + r.db; }).join(", ") + "  (solo lectura para respaldar; no puede modificar datos)");
}

function menu() {
  titulo("ESPEJO + DRP - Equipo JF (usar en este orden)");
  print(" primera vez : paso1_crearAdmin()        | sesiones siguientes: conectarAdmin()");
  print(" (CMD)       : 12_espejo_cargar_respaldo_EP3_EQUIPO_JF.bat");
  print("               paso2_verificarCarga()  paso3_activarAuditoria()  verUsuarios()");
  print(" operación   : paso4_backupCompleto(\"09:00\")  simularVentas(20, \"09:00-13:40\")");
  print("               paso5_incremental(\"13:40\")  simularVentas(5, \"13:45\")  paso5_incremental(\"13:50\")");
  print("               paso6_privilegioIndebido(\"13:58\")  paso5_incremental(\"14:00 cierre\")  simularVentas(3, \"14:02\")");
  print(" incidente   : paso7_borradoIndebido(\"Maule\", \"14:05\")  paso8_caidaPrimario(\"14:06\")");
  print("               probarRsStatus()  paso9_escrituraPostFailover(\"14:06\")");
  print(" respuesta   : paso10_auditoria(\"14:08\")  paso11_contencion(\"14:09\")  paso5_incremental(\"emergencia\")");
  print("               paso12_recuperar(\"14:10\")  (CMD) 10_...bat nX  verificarPostFailover()  paso10_auditoria(\"14:20\")");
  print(" cierre      : paso13_tiempos()   estadoReplica()");
  print(" control     : verificarPrerrequisitos()  validarPostRestauracion()  pruebaExcepciones()");
  print("               paso12_recuperar(\"ensayo\", { ensayo: true })   (recuperación completa sin tocar producción)");
  print(" respaldos   : crearCuentaServicio()   (cuenta del respaldo automático, script 13)");
}

print("[OK] funciones del espejo cargadas (" + hora() + "). Escribe menu() para ver los pasos.");
