// ============================================================
// EP1 · IDY1103 · Equipo JF · Script 04: base, colecciones, datos, usuarios y roles en MongoDB
// Detalle: README_scripts_EP1_EQUIPO_JF.txt
// ============================================================

// ------------------------------------------------------------
// B.1 - Crear base de datos y colecciones obligatorias
// ------------------------------------------------------------
use db_ep1_equipo_jf

db.createCollection('COL_CLIENTES_EP1_EQUIPO_JF')
db.createCollection('COL_PEDIDOS_EP1_EQUIPO_JF')
db.createCollection('COL_LOG_ACCESO_EP1_EQUIPO_JF')

// Verificación
show collections

// ------------------------------------------------------------
// Datos de prueba (necesarios para poder demostrar permisos)
// ------------------------------------------------------------
db.COL_CLIENTES_EP1_EQUIPO_JF.insertMany([
  { _id: 1, nombre: "Ana Torres", email: "ana.torres@correo.cl" },
  { _id: 2, nombre: "Pedro Soto", email: "pedro.soto@correo.cl" },
  { _id: 3, nombre: "Camila Reyes", email: "camila.reyes@correo.cl" }
])

db.COL_PEDIDOS_EP1_EQUIPO_JF.insertMany([
  { _id: 1, cliente_ref: 1, fecha: new Date("2026-09-01"), total: 45990 },
  { _id: 2, cliente_ref: 2, fecha: new Date("2026-09-03"), total: 12990 },
  { _id: 3, cliente_ref: 1, fecha: new Date("2026-09-05"), total: 78990 }
])

// ------------------------------------------------------------
// B.2 - Creación de usuarios obligatorios (punto 10 de la pauta)
// Nota: se agregó MONGO_USER_2 como extra, para replicar la
// misma granularidad de dos niveles de usuario operativo que
// existe en la parte relacional (APP_USER_1 / APP_USER_2).
// ------------------------------------------------------------
db.createUser({
  user: "MONGO_ADMIN_EP1_EQUIPO_JF",
  pwd: "password",
  roles: [{ role: "dbOwner", db: "db_ep1_equipo_jf" }]
})

db.createUser({
  user: "MONGO_USER_1_EP1_EQUIPO_JF",
  pwd: "password",
  roles: []
})

db.createUser({
  user: "MONGO_USER_2_EP1_EQUIPO_JF",
  pwd: "password",
  roles: []
})

db.createUser({
  user: "MONGO_AUDITOR_EP1_EQUIPO_JF",
  pwd: "password",
  roles: []
})

// ------------------------------------------------------------
// B.2 - Creación de roles personalizados (punto 11 de la pauta)
// Diseñados con mínimo privilegio: cada rol solo tiene las
// acciones y colecciones estrictamente necesarias.
// ------------------------------------------------------------

// Rol de solo lectura: consulta clientes y pedidos
db.createRole({
  role: "MONGO_READ_EP1_EQUIPO_JF",
  privileges: [
    { resource: { db: "db_ep1_equipo_jf", collection: "COL_CLIENTES_EP1_EQUIPO_JF" }, actions: ["find"] },
    { resource: { db: "db_ep1_equipo_jf", collection: "COL_PEDIDOS_EP1_EQUIPO_JF" }, actions: ["find"] }
  ],
  roles: []
})

// Rol de escritura controlada: solo puede find/insert/update
// sobre PEDIDOS. No tiene acceso a CLIENTES ni permiso de delete.
db.createRole({
  role: "MONGO_WRITE_EP1_EQUIPO_JF",
  privileges: [
    { resource: { db: "db_ep1_equipo_jf", collection: "COL_PEDIDOS_EP1_EQUIPO_JF" }, actions: ["find", "insert", "update"] }
  ],
  roles: []
})

// Rol de auditoría: solo puede leer la bitácora de accesos,
// nunca toca datos de negocio (clientes/pedidos).
db.createRole({
  role: "MONGO_AUDIT_EP1_EQUIPO_JF",
  privileges: [
    { resource: { db: "db_ep1_equipo_jf", collection: "COL_LOG_ACCESO_EP1_EQUIPO_JF" }, actions: ["find"] }
  ],
  roles: []
})

// ------------------------------------------------------------
// Asignación de roles a usuarios
// ------------------------------------------------------------

// MONGO_USER_1: lectura + escritura controlada
// (equivalente a APP_USER_2 en la parte relacional)
db.grantRolesToUser("MONGO_USER_1_EP1_EQUIPO_JF", [
  "MONGO_READ_EP1_EQUIPO_JF",
  "MONGO_WRITE_EP1_EQUIPO_JF"
])

// MONGO_USER_2: solo lectura, más restringido
// (equivalente a APP_USER_1 en la parte relacional)
db.grantRolesToUser("MONGO_USER_2_EP1_EQUIPO_JF", [
  "MONGO_READ_EP1_EQUIPO_JF"
])

// MONGO_AUDITOR: solo auditoría
db.grantRolesToUser("MONGO_AUDITOR_EP1_EQUIPO_JF", [
  "MONGO_AUDIT_EP1_EQUIPO_JF"
])

// ------------------------------------------------------------
// Verificación final
// ------------------------------------------------------------
db.getUsers()
db.getRoles({ showBuiltinRoles: false, showPrivileges: true })

// ------------------------------------------------------------
// C.1 - Activación de control de acceso (authorization)
// NOTA: este paso NO se ejecuta desde mongosh, se configura
// editando el archivo de configuración del servicio:
//   C:\Program Files\MongoDB\Server\8.3\bin\mongod.cfg
// Agregando:
//   security:
//     authorization: enabled
// y reiniciando el servicio "MongoDB Server" desde
// services.msc en Windows.
// ------------------------------------------------------------
