=====================================================================
 README - Scripts de la EP3 (IDY1103 Administración de Bases de Datos)
 Equipo JF: Jennifer Albornoz · Francisca Blanchard
 Caso: Salud Integral 360 · Continuidad operativa y DRP
=====================================================================

REGLA DE EJECUCIÓN
  .sql -> SQL Developer (F5, "Ejecutar script"), conectado como OWNER_JF
  .js  -> mongosh (load("ruta/al/script.js") o mongosh --file)
  .bat -> Símbolo del sistema (CMD). Revisar con clic derecho -> Editar,
          nunca con doble clic.
  .ps1 -> desde CMD: powershell -ExecutionPolicy Bypass -File <script> -Modo <modo>
  Ningún script contiene contraseñas: las piden las herramientas al
  ejecutarse (mongodump, mongorestore, mongoimport, 7-Zip, passwordPrompt).
  El respaldo automático (13) las lee de archivos cifrados con DPAPI en
  C:\ep3_svc, que solo puede descifrar el mismo usuario en el mismo equipo.

VERSIONES PROBADAS
  Oracle Database 21c Enterprise 21.3 · SQL Developer
  MongoDB Atlas 8.0.39 (M0, AWS São Paulo) · MongoDB Community Server 8.0.38
  mongosh 2.10.0 · MongoDB Database Tools 100.18.0 · MongoDB Compass 1.53.3
  7-Zip 26.06 x64 · Windows con OneDrive

PARÁMETROS QUE SE AJUSTAN AL INICIO DE CADA SCRIPT
  URI de Atlas ....... mongodb+srv://ep3-cluster.pmbfsqv.mongodb.net/?authSource=admin
  Usuario Atlas ...... jealbornoz_db_user
  Respaldos .......... C:\ep3_backups   (copia 3: %OneDrive%\ep3_backups_copia2)
  Bóveda ............. C:\ep3_boveda    (solo agregar: no se puede modificar ni borrar)
  Respaldo automático  C:\ep3_backups\automatico · logs en C:\ep3_backups\logs
  Credenciales DPAPI . C:\ep3_svc       (no se entregan)
  Espejo local ....... C:\ep3_rs\n1 n2 n3 (puertos 27020, 27018, 27019) + keyfile
  DRP ................ C:\ep3_drp (estado_drp.json + respaldos de la simulación)
  Recuperación ....... instancia aislada en localhost:27021
  NO usar el puerto 27017: pertenece a la instancia de la EP1.

ORDEN DE EJECUCIÓN
 Etapa 1 - Migración Oracle -> Atlas
  01_export_oracle_csv_EP3_EQUIPO_JF.sql      SQL Dev  6 tablas ep2_* -> CSV en C:\ep3_export
  02_import_csv_a_atlas_EP3_EQUIPO_JF.bat     CMD      mongoimport de los 6 CSV a raw_*
  03a_validacion_oracle_controles_EP3_EQUIPO_JF.sql SQL Dev conteos y sumas en Oracle
  03b_validacion_atlas_raw_EP3_EQUIPO_JF.js   mongosh  mismos controles en Atlas
  04_capa_documental_EP3_EQUIPO_JF.js         mongosh  orders embebido + cuarentena
  05a_consultas_ep2_oracle_EP3_EQUIPO_JF.sql  SQL Dev  Q1, Q2, Q3 de la EP2 (fecha de corte fija)
  05b_validacion_capa_documental_EP3_EQUIPO_JF.js mongosh conciliación + Q1, Q2, Q3
  06_indices_ep2_mongodb_EP3_EQUIPO_JF.js     mongosh  índices + explain ANTES/DESPUÉS

 Etapa 2 - Seguridad
  07_pruebas_permisos_roles_EP3_EQUIPO_JF.js  mongosh  18 pruebas de permisos
     (los roles y usuarios de prueba se crean en la interfaz de Atlas)

 Etapa 3 - Respaldo y restauración (IE1)
  08_backup_atlas_EP3_EQUIPO_JF.bat           CMD      mongodump + SHA-256 + 7-Zip AES-256
                                                       + prueba + copia a OneDrive
  09_restore_prueba_EP3_EQUIPO_JF.bat         CMD      busca una copia íntegra (C:\ep3_backups ->
                                                       OneDrive -> bóveda), descifra y restaura
                                                       en db_ep3_restore_prueba, con reintentos
                                                       y log en C:\ep3_backups\logs
                                                       parámetros opcionales:
                                                         copia2       empieza por OneDrive
                                                         simular_dano prueba con una copia
                                                                      temporal alterada
  09b_verificacion_restore_EP3_EQUIPO_JF.js   mongosh  31 controles ANTES vs DESPUÉS
                                                       (al final: dropDatabase de la BD de prueba)

 Etapa 4 - Servidor espejo, alta disponibilidad y DRP (IE2 e IE3)
  10_espejo_iniciar_nodos_EP3_EQUIPO_JF.bat   CMD      crea el keyFile y enciende rs_ep3
                                                       (parámetro opcional n1|n2|n3: un nodo)
  11_espejo_funciones_EP3_EQUIPO_JF.js        mongosh  funciones del espejo y del DRP (menu())
  12_espejo_cargar_respaldo_EP3_EQUIPO_JF.bat CMD      carga el último respaldo cifrado en rs_ep3

 Etapa 5 - Respaldo automático y protección (con el espejo encendido)
  [mongosh, script 11 cargado] conectarAdmin() -> crearCuentaServicio()
                                                       crea ep3_svc_backup (solo rol backup)
  14_boveda_respaldos_EP3_EQUIPO_JF.bat       CMD      crea C:\ep3_boveda (solo agregar),
                                                       prueba la protección y copia el último
                                                       respaldo (parámetro liberar: quita los
                                                       permisos especiales)
  13_backup_automatico_EP3_EQUIPO_JF.ps1      PowerShell
                                                       respaldo automático. Modos:
                                                       Credencial  guarda las claves (una vez)
                                                       Instalar    crea la tarea programada
                                                                   (09:00, cada 10 min, 5 h)
                                                       Ejecutar    un respaldo (lo usa la tarea)
                                                                   -SimularFallo: prueba de reintentos
                                                       Estado      tarea, último resultado y log
                                                       Quitar      elimina la tarea

 Secuencia del DRP (dentro de mongosh, después de load del script 11):
  paso1_crearAdmin() (solo la primera vez; crea también roles y usuarios)
  sesiones siguientes: conectarAdmin()  (y crearRolesYUsuarios() para restablecer permisos)
  [CMD: script 12] -> paso2_verificarCarga() -> paso3_activarAuditoria()
  paso4_backupCompleto("09:00") -> simularVentas(20,"09:00-13:40") -> paso5_incremental("13:40")
  simularVentas(5,"13:45") -> paso5_incremental("13:50") -> paso6_privilegioIndebido("13:58")
  paso5_incremental("14:00 cierre") -> simularVentas(3,"14:02") -> paso7_borradoIndebido("Maule","14:05")
  paso8_caidaPrimario("14:06")  [CMD: taskkill /F /PID <PID que muestra mongosh>]
  probarRsStatus() -> paso9_escrituraPostFailover("14:06") -> paso10_auditoria("14:08")
  paso11_contencion("14:09") -> paso5_incremental("emergencia") -> paso12_recuperar("14:10")
  [CMD: script 10 n2] -> verificarPostFailover() -> paso10_auditoria("14:20") -> paso13_tiempos()

 Controles de la recuperación (script 11 v7):
  verificarPrerrequisitos({ recuperacion: true })  archivos, SHA-256, cadena de incrementales,
                                                   puerto 27021 y espacio (paso12 la ejecuta solo)
  validarPostRestauracion()                        28 controles antes de reabrir el servicio
  pruebaExcepciones()  /  pruebaExcepciones(4)     6 fallas controladas (el caso 4 necesita
                                                   el puerto 27021 ocupado por otro programa)
  paso12_recuperar("ensayo", { ensayo: true })     recuperación completa sin tocar producción

VERIFICACIONES (smoke test adaptado a MongoDB)
  03b, 05b, 09b y paso2_verificarCarga() cumplen el rol del smoke test de
  la pauta: conteos, sumas de control, muestra de registros e índices,
  comparados ANTES vs DESPUÉS.

HISTORIAL DE CAMBIOS RELEVANTES
  02  ?authSource=admin en la URI (bad auth en el primer intento)
  04  v2: colección temporal tmp_orders_build (mongosh no expone db._nombre)
  08  v4: la prueba del .7z pide la contraseña (antes -p vacío), hasta 3 intentos
  09  v2: restaura respaldos cifrados .7z
      v3: busca una copia íntegra en 3 lugares, reintentos (descifrado y
          mongorestore), contraseña de Atlas una sola vez, log, simular_dano
  11  v4: quita marcas de pegado ESC[200~ / ESC[201~ de las contraseñas
      v5: ventas simuladas con _id >= 100001
      v6: borradosEnOplog acepta una base o una conexión
      v7: prerrequisitos antes de recuperar, reintentos, plan B, validación
          de 28 controles, prueba de excepciones, modo ensayo y cuenta
          ep3_svc_backup para el respaldo automático
  13  v1: respaldo automático con DPAPI, reintentos, log y 3 copias
          verificadas; comprueba la conexión antes de mongodump (sin
          servidor, mongodump esperaba sin límite)
  14  v1: bóveda de respaldos con permisos de solo agregar

=====================================================================
 DETALLE DE CADA SCRIPT
 (explicaciones que antes estaban en el encabezado de cada archivo)
=====================================================================

01_export_oracle_csv_EP3_EQUIPO_JF.sql
  Qué hace: Exportación de las 6 tablas a CSV.
  Conexión: OWNER_JF (usuario OWNER_EP1_EQUIPO_JF)
  Ejecutar con "Ejecutar script" (F5), NO con Ctrl+Enter.
  Requisito previo: crear la carpeta C:\ep3_export

02_import_csv_a_atlas_EP3_EQUIPO_JF.bat
  Qué hace: Importación de los 6 CSV a Atlas (capa raw).
  Base de datos destino: db_ep3_equipo_jf
  Requisito: haber ejecutado el script 01 (C:\ep3_export\*.csv)
  La contrasena NO se escribe en el script: mongoimport la pide
  en cada comando (no queda en pantalla ni en el archivo).

03a_validacion_oracle_controles_EP3_EQUIPO_JF.sql
  Qué hace: Controles de la migración en Oracle (origen).
  Conexión: OWNER_JF. Ejecutar con F5.
  Se compara contra el script 03b (MongoDB Atlas, capa raw).
  Nivel 1: conteo de filas por tabla.
  Nivel 2: sumas de control (prueban que los VALORES llegaron
           intactos, no solo la cantidad de filas).

03b_validacion_atlas_raw_EP3_EQUIPO_JF.js
  Qué hace: Controles de la migración en Atlas (destino).
  Ejecutar en mongosh conectado a db_ep3_equipo_jf:
    mongosh "mongodb+srv://ep3-cluster.pmbfsqv.mongodb.net/db_ep3_equipo_jf" --apiVersion 1 --username jealbornoz_db_user
    load("ruta\\03b_validacion_atlas_raw_EP3_EQUIPO_JF.js")   (o pegar el contenido)
  Se compara contra el script 03a (Oracle).

04_capa_documental_EP3_EQUIPO_JF.js
  Qué hace: Capa documental y cuarentena.
  Base: db_ep3_equipo_jf  |  Origen: capa raw (copia fiel de Oracle)
  Ejecutar en mongosh conectado a db_ep3_equipo_jf (pegar completo).

  Regla de calidad exigida: "primero limpiar, después ordenar; lo que se
  limpia NO se elimina: se guarda para que el dueño decida".
    - La capa raw NO se modifica (es el original).
    - Los pedidos que no pasan las reglas de calidad van a la
      colección "cuarentena", completos y con su motivo.
    - Control: orders + cuarentena = raw_orders (nada se pierde).
  Es repetible: $out reemplaza las colecciones destino cada vez.
  v2 (22-11-2026): colección temporal renombrada a tmp_orders_build.

05a_consultas_ep2_oracle_EP3_EQUIPO_JF.sql
  Qué hace: Consultas críticas de la EP2 con fecha de corte fija.
  Conexión: OWNER_JF. Ejecutar con F5.

  En la EP2 el filtro era SYSDATE - 30. Hoy SYSDATE es otro día,
  así que se usa una fecha de corte FIJA y reproducible:
    corte = fecha máxima de la tabla - 30 días
  La misma regla se aplica en MongoDB, para comparar lo mismo.

05b_validacion_capa_documental_EP3_EQUIPO_JF.js
  Qué hace: Conciliación y consultas críticas en MongoDB.
    Parte A: conciliación  (orders + cuarentena = capa raw)
    Parte B: las 3 consultas críticas de la EP2 en MongoDB, con la
             misma fecha de corte fija que el script 05a (Oracle)
  Ejecutar en mongosh conectado a db_ep3_equipo_jf (pegar completo).

  "Modelo completo" = orders ∪ cuarentena: para comparar con Oracle
  se incluyen los pedidos en cuarentena (no se borraron, solo se
  apartaron). $unionWith los suma a la consulta sin moverlos.

06_indices_ep2_mongodb_EP3_EQUIPO_JF.js
  Qué hace: Índices equivalentes a la EP2 y medición ANTES/DESPUÉS.
  Ejecutar en mongosh conectado a db_ep3_equipo_jf (pegar completo).

  Equivalencia con los índices de la EP2 (Oracle):
    idx_ep2_ord_ts_status   -> idx_ord_ts_status        (Consulta 1)
    idx_ep2_ord_cust_status -> idx_ord_status_segment   (Consulta 2)
    idx_ep2_cus_segment     -> absorbido en el anterior (segmento embebido)
    idx_ep2_pay_paid        -> idx_ord_pay_paid_ts      (Consulta 3, multikey)
    idx_ep2_oi_order        -> NO necesario: ítems embebidos (sin JOIN)
    idx_ep2_ord_order_store -> NO necesario: sucursal embebida (sin JOIN)
  Las consultas se miden sobre "orders" (vista de negocio, datos limpios).

07_pruebas_permisos_roles_EP3_EQUIPO_JF.js
  Qué hace: Pruebas de permisos de los roles.
  Ejecutar en mongosh conectado a db_ep3_equipo_jf con CADA usuario:
    prueba_auditor     (rol_auditor)
    prueba_ejecutante  (rol_ejecutante)
    jealbornoz_db_user (limpieza final del documento de prueba)
  El script detecta solo el usuario conectado y ejecuta sus pruebas.

  SEGURIDAD DE LA PRUEBA: ninguna prueba puede dañar datos reales
  aunque un rol estuviera mal configurado:
    - los borrados apuntan SOLO al documento de prueba _id 999999
    - el "drop" apunta a una colección que no existe

08_backup_atlas_EP3_EQUIPO_JF.bat
  Qué hace: Respaldo completo cifrado con dos copias (3-2-1).
  Respaldo logico COMPLETO (mongodump) de db_ep3_equipo_jf en Atlas M0
  siguiendo la regla 3-2-1:
    copia 1 = datos en Atlas | copia 2 = C:\ep3_backups (cifrada)
    copia 3 = OneDrive\ep3_backups_copia2 (cifrada, fuera del equipo)
  Pasos: 1) mongodump  2) SHA-256 del respaldo  3) cifrado 7-Zip AES-256
         con nombres cifrados (-mhe=on)  4) prueba del 7z  5) borra el
         respaldo SIN cifrar  6) segunda copia + SHA-256 de ambas copias.
  Contrasenas: la de Atlas la pide mongodump y la de cifrado la pide
  7-Zip (2 veces: al cifrar y al probar). NUNCA se escriben aqui.
  7-Zip NO pide confirmacion al cifrar: por eso el paso 4 prueba el
  archivo (hasta 3 intentos) y, si no coincide, NO se borra el original.
  La contrasena de cifrado la custodia la propietaria (rol_propietario).
  Limitacion M0: no admite --oplog ni snapshots de Atlas (Cloud Backup).
  Ejecutar en "Simbolo del sistema" (CMD).

09_restore_prueba_EP3_EQUIPO_JF.bat
  Qué hace: Prueba de restauración en db_ep3_restore_prueba.
  Prueba de restauracion del respaldo cifrado MAS RECIENTE en una base
  ALTERNATIVA (db_ep3_restore_prueba). La base original NO se toca.
  Uso:
                                                     COPIA TEMPORAL alterada en 1 byte
  Pasos: 1) busca una copia integra (SHA-256 del .7z); si una esta danada pasa
            sola a la siguiente: C:\ep3_backups -> OneDrive -> C:\ep3_boveda
         2) descifra en carpeta temporal (hasta 3 intentos de contrasena)
         3) SHA-256 del respaldo interno
         4) mongorestore --nsFrom/--nsTo (hasta 3 intentos, 30 s entre intentos)
         5) borra la carpeta temporal
  Cada ejecucion queda registrada en C:\ep3_backups\logs\restore_<fecha_hora>.log
  Contrasenas: Atlas y cifrado. Se piden al ejecutar; NUNCA se escriben aqui.
  La de Atlas se pide una sola vez y se entrega a mongorestore en un archivo
  --config temporal que se borra al terminar.

09b_verificacion_restore_EP3_EQUIPO_JF.js
  Qué hace: Verificación de la restauración (original vs restaurada).
  Compara la base original con la restaurada (antes vs despues):
    [1] conteo por coleccion  [2] sumas de control (Decimal128)
    [3] 3 documentos al azar identicos  [4] indices restaurados
  Ejecutar en mongosh conectado a Atlas como jealbornoz_db_user.
  Al final (despues de las capturas) se borra la base de prueba con la
  linea indicada abajo.

10_espejo_iniciar_nodos_EP3_EQUIPO_JF.bat
  Qué hace: Inicio del replica set local rs_ep3 con keyFile.
  Inicia el replica set local rs_ep3 ("servidor espejo") CON
  autenticacion interna (keyFile). Cada nodo corre en su propia
  ventana minimizada; el registro de cada nodo queda en
  C:\ep3_rs\nX\mongod.log
  Uso:
                                      (tambien n2 o n3; para reincorporar)
  keyFile: clave compartida entre los nodos (756 bytes aleatorios en
  base64). Se genera una sola vez y solo tu usuario de Windows puede
  leerla (icacls). Con keyFile, MongoDB exige usuario y contrasena.
  Nodos: n1=27020  n2=27018  n3=27019  (27017 = instancia EP1, no se toca)

11_espejo_funciones_EP3_EQUIPO_JF.js
  Qué hace: Funciones del servidor espejo y simulación del DRP.
  Funciones para el SERVIDOR ESPEJO (replica set local rs_ep3 con
  keyFile) y la SIMULACION DEL DRP de las 14:05.

  Uso (en mongosh conectado al replica set local):
    mongosh "mongodb://localhost:27020,localhost:27018,localhost:27019/?replicaSet=rs_ep3"
    load("C:/ruta/a/scripts/11_espejo_funciones_EP3_EQUIPO_JF.js")
    menu()

  Cuentas (todas en la base admin; roles personalizados en admin):
    ep3_admin_local       root            DBA / emergencia (Jennifer). Clave definida al crearla.
    jalbornoz_propietaria rol_propietario dueña de los datos (Jennifer)
    auditor_local         rol_auditor     función auditora (en Atlas: Francisca)
    app_ventas            rol_ejecutante  aplicación de ventas (simulada)
    soporte_externo       rol_ejecutante  proveedor de soporte (simulado)
    dba_turno             userAdminAnyDatabase  DBA de turno (simulado)
    ep3_backup            backup + restore      proceso de respaldo
    ep3_svc_backup        backup                respaldo automático (clave fija, guardada con DPAPI)
  Las claves de las cuentas de servicio y de prueba se GENERAN AL AZAR
  en cada sesión y viven solo en memoria: nunca se muestran ni se
  escriben en archivos. Para las herramientas (mongodump/mongorestore)
  se pasan por un archivo --config temporal que se borra al terminar.

  Auditoría: MongoDB Community no trae auditLog (es de Enterprise).
  Se usa el PROFILER nivel 2 (registra cada operación con su usuario)
  en db_ep3_equipo_jf y admin de los 3 nodos + el OPLOG (qué y cuándo).

  v7: la recuperación (paso12) revisa los requisitos antes de empezar,
  reintenta los pasos que fallan, valida el resultado con
  validarPostRestauracion() y tiene un modo ensayo que no modifica
  producción. pruebaExcepciones() provoca fallas controladas para
  comprobar que se detectan. crearCuentaServicio() crea la cuenta
  ep3_svc_backup que usa el respaldo automático (script 13).

12_espejo_cargar_respaldo_EP3_EQUIPO_JF.bat
  Qué hace: Carga del servidor espejo con el último respaldo cifrado.
  Carga del "servidor espejo" (replica set local rs_ep3) con el
  respaldo cifrado MAS RECIENTE de Atlas (script 08). Es la carga
  "nocturna" del servidor espejo.
  Pasos: 1) SHA-256 del .7z  2) descifrado en carpeta temporal
         3) SHA-256 del respaldo interno  4) mongorestore al espejo
            (solo db_ep3_equipo_jf, reemplaza la anterior con --drop)
         5) borra la copia descifrada temporal
  Contrasenas: la de cifrado (7-Zip) y la de ep3_admin_local
  (mongorestore). NUNCA se escriben en este archivo.

13_backup_automatico_EP3_EQUIPO_JF.ps1
  Qué hace: Respaldo automático del servidor espejo.
  Respaldo AUTOMÁTICO del servidor espejo (replica set rs_ep3) sin
  intervención de una persona: mongodump + SHA-256 + cifrado AES-256 +
  prueba + copias en la bóveda protegida y en OneDrive, con reintentos
  y registro (log) de cada ejecución.

  Credenciales: la cuenta ep3_svc_backup (solo rol backup) y la clave de
  cifrado se guardan con DPAPI de Windows: solo el mismo usuario en el
  mismo equipo puede descifrarlas. Nunca se escriben en este script.

  Uso (PowerShell):
    powershell -ExecutionPolicy Bypass -File .\13_backup_automatico_EP3_EQUIPO_JF.ps1 -Modo Credencial
    powershell -ExecutionPolicy Bypass -File .\13_backup_automatico_EP3_EQUIPO_JF.ps1 -Modo Instalar
    powershell -ExecutionPolicy Bypass -File .\13_backup_automatico_EP3_EQUIPO_JF.ps1 -Modo Ejecutar
    powershell -ExecutionPolicy Bypass -File .\13_backup_automatico_EP3_EQUIPO_JF.ps1 -Modo Estado
    powershell -ExecutionPolicy Bypass -File .\13_backup_automatico_EP3_EQUIPO_JF.ps1 -Modo Quitar
  Prueba de falla controlada (servidor inexistente):
    ... -Modo Ejecutar -SimularFallo

  Modos:
    Credencial  guarda las claves (una vez)
    Instalar    crea la tarea programada: diaria, de 09:00 a 14:00, cada 10 minutos
    Ejecutar    hace un respaldo (es lo que ejecuta la tarea)
    Estado      muestra la tarea, su último resultado y el final del log
    Quitar      elimina la tarea programada
  Código de salida: 0 = respaldo correcto, 1 = falla (queda en el log y
  en el "último resultado" de la tarea).

14_boveda_respaldos_EP3_EQUIPO_JF.bat
  Qué hace: Bóveda de respaldos protegida contra borrado.
  Carpeta "boveda" para respaldos, protegida contra borrado y
  modificacion (defensa basica frente a ransomware y errores).
  Permisos NTFS que aplica:
    - el usuario puede LEER y AGREGAR archivos nuevos
    - NO puede modificar ni borrar los archivos que ya estan
    - SYSTEM conserva control total
  Prueba la proteccion con un archivo de control y deja en la boveda
  una copia del ultimo respaldo cifrado de Atlas (copia adicional).
  Uso:
  Limitacion: el dueno de los archivos puede volver a cambiar los
  permisos (icacls). La proteccion fuerte requiere un almacenamiento
  inmutable o una copia desconectada (ver informe).
