// ============================================================
// EP3 · IDY1103 · Equipo JF · Script 07: pruebas de permisos de los roles
// mongosh con cada usuario de prueba; el script detecta el usuario conectado
// Detalle: README_scripts_EP3_EQUIPO_JF.txt
// ============================================================

const DOC_PRUEBA = 999999;
const info = db.runCommand({ connectionStatus: 1 }).authInfo;
const usuario = info.authenticatedUsers.length ? info.authenticatedUsers[0].user : "(sin autenticar)";
print("pruebas de permisos medido_en: " + new Date().toISOString());
print("usuario conectado: " + usuario);
print("roles del usuario: " + info.authenticatedUserRoles.map(r => r.role + "@" + r.db).join(", "));
print("---------------------------------------------------------------------");

let ok = 0, fallas = 0;
function prueba(descripcion, esperado, fn) {
  let obtenido, detalle;
  try { const r = fn(); obtenido = "PERMITIDO"; detalle = (r === undefined ? "" : JSON.stringify(r)); }
  catch (e) { obtenido = "DENEGADO"; detalle = (e.codeName || e.code || "") + " " + (e.errmsg || e.message || ""); }
  const coincide = (obtenido === esperado);
  coincide ? ok++ : fallas++;
  print((coincide ? "[OK]    " : "[FALLA] ") + descripcion.padEnd(46) + " esperado=" + esperado.padEnd(10) + " obtenido=" + obtenido);
  if (obtenido === "DENEGADO") print("        -> " + detalle.substring(0, 110));
}

if (usuario === "prueba_auditor") {
  print("=== ROL AUDITOR: solo lectura ===");
  prueba("leer orders (countDocuments)",            "PERMITIDO", () => db.orders.countDocuments());
  prueba("leer cuarentena (countDocuments)",        "PERMITIDO", () => db.cuarentena.countDocuments());
  prueba("leer capa raw (raw_orders)",              "PERMITIDO", () => db.raw_orders.countDocuments());
  prueba("insertar en orders",                      "DENEGADO",  () => db.orders.insertOne({ _id: DOC_PRUEBA, prueba_permisos: true }));
  prueba("modificar orders",                        "DENEGADO",  () => db.orders.updateOne({ _id: DOC_PRUEBA }, { $set: { x: 1 } }));
  prueba("borrar en orders",                        "DENEGADO",  () => db.orders.deleteOne({ _id: DOC_PRUEBA }));
  prueba("borrar en cuarentena",                    "DENEGADO",  () => db.cuarentena.deleteOne({ clave_origen: DOC_PRUEBA }));
  prueba("eliminar una colección (drop)",           "DENEGADO",  () => db.getCollection("no_existe_prueba").drop());
}
else if (usuario === "prueba_ejecutante") {
  print("=== ROL EJECUTANTE: opera pedidos, no borra ===");
  prueba("leer orders",                             "PERMITIDO", () => db.orders.countDocuments());
  prueba("leer customers",                          "PERMITIDO", () => db.customers.countDocuments());
  prueba("leer capa raw (raw_orders)",              "DENEGADO",  () => db.raw_orders.countDocuments());
  prueba("leer cuarentena",                         "DENEGADO",  () => db.cuarentena.countDocuments());
  prueba("insertar pedido de prueba en orders",     "PERMITIDO", () => db.orders.insertOne({ _id: DOC_PRUEBA, prueba_permisos: true,
                                                        creado_por: usuario, creado_en: new Date() }).acknowledged);
  prueba("modificar pedido de prueba en orders",    "PERMITIDO", () => db.orders.updateOne({ _id: DOC_PRUEBA },
                                                        { $set: { actualizado_por: usuario, actualizado_en: new Date() } }).modifiedCount);
  prueba("borrar pedido de prueba (deleteOne)",     "DENEGADO",  () => db.orders.deleteOne({ _id: DOC_PRUEBA }));
  prueba("borrado masivo (deleteMany)",             "DENEGADO",  () => db.orders.deleteMany({ _id: DOC_PRUEBA }));
  prueba("insertar en customers",                   "DENEGADO",  () => db.customers.insertOne({ _id: DOC_PRUEBA, prueba_permisos: true }));
  prueba("eliminar una colección (drop)",           "DENEGADO",  () => db.getCollection("no_existe_prueba").drop());
}
else if (usuario === "jealbornoz_db_user") {
  print("=== ADMINISTRADORA: limpieza del documento de prueba ===");
  print("documento de prueba antes: " + JSON.stringify(db.orders.findOne({ _id: DOC_PRUEBA })));
  print("borrado: " + JSON.stringify(db.orders.deleteOne({ _id: DOC_PRUEBA })));
  print("orders después de la limpieza: " + db.orders.countDocuments() + "   (esperado 17194)");
}
else {
  print("Usuario no contemplado en este script.");
}

print("---------------------------------------------------------------------");
print("resultado: " + ok + " pruebas coinciden con lo esperado, " + fallas + " no coinciden");
print("fin pruebas: " + new Date().toISOString());
