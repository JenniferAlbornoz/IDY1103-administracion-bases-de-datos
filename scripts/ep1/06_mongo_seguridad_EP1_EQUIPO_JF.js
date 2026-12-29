// ============================================================
// EP1 · IDY1103 · Equipo JF · Script 06: políticas de seguridad y buenas prácticas en MongoDB (ítem C)
// Detalle: README_scripts_EP1_EQUIPO_JF.txt
// ============================================================

// ------------------------------------------------------------
// C.1 - Políticas de contraseña
// MongoDB Community no incluye políticas nativas de expiración
// ni bloqueo por intentos fallidos (funcionalidad reservada
// para Enterprise/Atlas). Las medidas implementadas son:
//   1) Complejidad de contraseñas (mayúscula+minúscula+número+
//      símbolo), ya usada al crear cada usuario.
//   2) Mecanismo de hash seguro (SCRAM), verificable así:
// ------------------------------------------------------------
db.getUsers({ filter: { user: "MONGO_ADMIN_EP1_EQUIPO_JF" } })
// Resultado esperado: mechanisms: [ 'SCRAM-SHA-1', 'SCRAM-SHA-256' ]


// ------------------------------------------------------------
// C.2 - Auditoría
// Se activó el control de acceso (ver notas de instalación en
// el script 01) y se registran manualmente en la colección de
// logs los resultados reales de las pruebas de acceso, dado que
// un mecanismo de logging automático excede el alcance de este
// ejercicio. Cubre las 3 categorías que exige la pauta:
// ------------------------------------------------------------

// Login exitoso / fallido
db.COL_LOG_ACCESO_EP1_EQUIPO_JF.insertOne({ usuario: "MONGO_USER_1_EP1_EQUIPO_JF", accion: "login", coleccion: null, resultado: "EXITOSO", fecha: new Date() })
db.COL_LOG_ACCESO_EP1_EQUIPO_JF.insertOne({ usuario: "MONGO_AUDITOR_EP1_EQUIPO_JF", accion: "login", coleccion: null, resultado: "EXITOSO", fecha: new Date() })
db.COL_LOG_ACCESO_EP1_EQUIPO_JF.insertOne({ usuario: "MONGO_USER_1_EP1_EQUIPO_JF", accion: "login", coleccion: null, resultado: "FALLIDO - password incorrecta", fecha: new Date() })

// Acceso a objetos sensibles (permitido/denegado)
db.COL_LOG_ACCESO_EP1_EQUIPO_JF.insertOne({ usuario: "MONGO_USER_1_EP1_EQUIPO_JF", accion: "insert", coleccion: "COL_CLIENTES_EP1_EQUIPO_JF", resultado: "DENEGADO", fecha: new Date() })
db.COL_LOG_ACCESO_EP1_EQUIPO_JF.insertOne({ usuario: "MONGO_USER_1_EP1_EQUIPO_JF", accion: "insert", coleccion: "COL_PEDIDOS_EP1_EQUIPO_JF", resultado: "PERMITIDO", fecha: new Date() })
db.COL_LOG_ACCESO_EP1_EQUIPO_JF.insertOne({ usuario: "MONGO_AUDITOR_EP1_EQUIPO_JF", accion: "find", coleccion: "COL_CLIENTES_EP1_EQUIPO_JF", resultado: "DENEGADO", fecha: new Date() })
db.COL_LOG_ACCESO_EP1_EQUIPO_JF.insertOne({ usuario: "MONGO_USER_2_EP1_EQUIPO_JF", accion: "insert", coleccion: "COL_PEDIDOS_EP1_EQUIPO_JF", resultado: "DENEGADO", fecha: new Date() })

// Verificación final (7 registros: login + fallido + accesos)
db.COL_LOG_ACCESO_EP1_EQUIPO_JF.find()


// ------------------------------------------------------------
// C.3 - Cifrado (documentación de limitación real)
// MongoDB Community no incluye cifrado en reposo (TDE) de forma
// nativa (reservado para Enterprise/Atlas). Activar TLS con
// certificados propios excede el alcance de este ejercicio.
// ------------------------------------------------------------
db.runCommand({ connectionStatus: 1 })
db.hello()
// Control compensatorio: net.bindIp = 127.0.0.1 en mongod.cfg,
// es decir, el servidor solo acepta conexiones locales
// (loopback), por lo que el tráfico nunca circula por red
// externa. Mejora propuesta: migrar a MongoDB Atlas, que trae
// TLS activado por defecto, o habilitar TLS manual con
// certificados en un entorno de producción real.


// ------------------------------------------------------------
// C.4 - Respaldo y monitoreo
// ------------------------------------------------------------

// Respaldo real (ejecutar desde CMD, no desde mongosh):
// mongodump --db db_ep1_equipo_jf --username MONGO_ADMIN_EP1_EQUIPO_JF ^
//   --password 'password' --authenticationDatabase db_ep1_equipo_jf ^
//   --out C:\Users\Jennifer\Desktop\backup_ep1_equipo_jf

// Monitoreo básico:
db.stats()
// Muestra: cantidad de colecciones, documentos, índices y tamaño total

db.serverStatus().connections
// NOTA: este comando devuelve error "Unauthorized" con
// MONGO_ADMIN, ya que su rol (dbOwner) está acotado solo a su
// propia base, sin privilegios de administración a nivel de
// todo el servidor -- esto es evidencia de mínimo privilegio
// bien aplicado, no una falla.

db.getCollectionInfos()
// Verificación de las 3 colecciones existentes

db.COL_PEDIDOS_EP1_EQUIPO_JF.getIndexes()
// Verificación de índices de una colección específica
