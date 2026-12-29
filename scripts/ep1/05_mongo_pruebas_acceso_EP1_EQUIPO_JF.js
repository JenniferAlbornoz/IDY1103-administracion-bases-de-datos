// ============================================================
// EP1 · IDY1103 · Equipo JF · Script 05: pruebas de acceso permitido y denegado en MongoDB (B.3)
// Cada bloque con su usuario: mongosh -u <usuario> o db.auth(usuario, clave)
// Detalle: README_scripts_EP1_EQUIPO_JF.txt
// ============================================================

use db_ep1_equipo_jf


// ------------------------------------------------------------
// PRUEBA 0 - Sin autenticación (control de acceso activo)
// Verifica que, sin loguearse, no se pueda ver ni operar nada.
// Resultado esperado: no se listan bases / error de autorización.
// ------------------------------------------------------------
// (ejecutar en una sesión de mongosh recién abierta, sin login)
show dbs


// ------------------------------------------------------------
// PRUEBA 1 - MONGO_ADMIN
// Debe poder autenticarse sin problemas (control total sobre
// su base, rol dbOwner).
// ------------------------------------------------------------
// mongosh -u MONGO_ADMIN_EP1_EQUIPO_JF -p 'password' --authenticationDatabase db_ep1_equipo_jf


// ------------------------------------------------------------
// PRUEBA 2 - MONGO_USER_1 (lectura + escritura controlada)
// ------------------------------------------------------------
// mongosh -u MONGO_USER_1_EP1_EQUIPO_JF -p 'password' --authenticationDatabase db_ep1_equipo_jf

use db_ep1_equipo_jf

// 2.1 - PERMITIDO: lectura de clientes
db.COL_CLIENTES_EP1_EQUIPO_JF.find()

// 2.2 - PERMITIDO: lectura de pedidos
db.COL_PEDIDOS_EP1_EQUIPO_JF.find()

// 2.3 - DENEGADO: no tiene permiso de escritura en CLIENTES
db.COL_CLIENTES_EP1_EQUIPO_JF.insertOne({ nombre: "Intento no autorizado", email: "hack@test.cl" })
// Resultado esperado: MongoServerError[Unauthorized]

// 2.4 - PERMITIDO: sí tiene permiso de escritura en PEDIDOS
db.COL_PEDIDOS_EP1_EQUIPO_JF.insertOne({ _id: 4, cliente_ref: 3, fecha: new Date("2026-09-08"), total: 25990 })


// ------------------------------------------------------------
// PRUEBA 3 - MONGO_USER_2 (solo lectura, más restringido)
// ------------------------------------------------------------
// mongosh -u MONGO_USER_2_EP1_EQUIPO_JF -p 'password' --authenticationDatabase db_ep1_equipo_jf

use db_ep1_equipo_jf

// 3.1 - PERMITIDO: lectura de clientes
db.COL_CLIENTES_EP1_EQUIPO_JF.find()

// 3.2 - DENEGADO: no tiene rol de escritura (solo MONGO_READ)
db.COL_PEDIDOS_EP1_EQUIPO_JF.insertOne({ _id: 5, cliente_ref: 2, fecha: new Date("2026-09-09"), total: 9990 })
// Resultado esperado: MongoServerError[Unauthorized]


// ------------------------------------------------------------
// PRUEBA 4 - MONGO_AUDITOR (solo auditoría)
// ------------------------------------------------------------
// mongosh -u MONGO_AUDITOR_EP1_EQUIPO_JF -p 'password' --authenticationDatabase db_ep1_equipo_jf

use db_ep1_equipo_jf

// 4.1 - PERMITIDO: lectura de la bitácora de accesos
db.COL_LOG_ACCESO_EP1_EQUIPO_JF.find()

// 4.2 - DENEGADO: no tiene acceso a datos de negocio (clientes)
db.COL_CLIENTES_EP1_EQUIPO_JF.find()
// Resultado esperado: MongoServerError[Unauthorized]

// 4.3 - DENEGADO: no puede modificar pedidos (solo lectura de logs)
db.COL_PEDIDOS_EP1_EQUIPO_JF.updateOne({ _id: 1 }, { $set: { total: 0 } })
// Resultado esperado: MongoServerError[Unauthorized]

// Nota: el registro de estos resultados en la bitácora de
// auditoría (colección COL_LOG_ACCESO) se encuentra en el
// script 03_mongo_seguridad_EP1_EQUIPO_JF.js (sección C.2).
