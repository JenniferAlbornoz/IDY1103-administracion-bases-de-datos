=====================================================================
 README - Scripts de la EFT (IDY1103 Administración de Bases de Datos)
 Equipo JF: Jennifer Albornoz · Francisca Blanchard
 Caso: Salud Integral 360 · Solución integrada en Oracle Cloud (OCI)
=====================================================================

ENTORNO
  Oracle Autonomous Database 26ai (23.26.4.1.0), OCI Always Free, región
  US West (Phoenix):
    SALUD360PROD     producción (dominio PHX-AD-3)
    SALUD360RESTORE  ambiente alternativo de recuperación (dominio PHX-AD-1)
  Bucket privado respaldo-eft-salud360 (Object Storage, con versiones).
  Herramienta: Database Actions > SQL (navegador).

REGLA DE EJECUCIÓN
  .sql -> Database Actions > SQL, con "Ejecutar script" (F5) y revisando
          la pestaña "Salida de Script". La base y el usuario de cada
          script están en su primera línea.
  .py  -> Python 3 en el equipo (solo el script 01).
  Ningún script contiene contraseñas ni el token de OCI: se escriben al
  momento de ejecutar (texto ESCRIBE_AQUI_LA_CONTRASEÑA o variables de
  enlace :usuario_oci y :token_oci) y se guardan en el gestor de
  contraseñas.

ORDEN DE EJECUCIÓN
 Etapa 1 - Carga del caso en OCI
  01_limpieza_csv_EFT_EQUIPO_JF.py              Python   CSV de la EP3 -> carpeta datos_csv
  02_usuario_propietario_EFT_EQUIPO_JF.sql      ADMIN    usuario dueño de los datos OWNER_JF
  03_tablas_EFT_EQUIPO_JF.sql                   OWNER_JF 6 tablas del caso (DDL de la EP2)
      (carga de los 6 CSV con Database Actions > Carga de datos)
  04_validacion_carga_EFT_EQUIPO_JF.sql         OWNER_JF identidades + conteo: 142.020 filas

 Etapa 2 - Respaldo y restauración
  05_credencial_object_storage_EFT_EQUIPO_JF.sql ADMIN   credencial para el bucket (PROD y RESTORE)
  07_validacion_antes_despues_EFT_EQUIPO_JF.sql ADMIN    valores ANTES en PROD
  06_respaldo_datapump_prod_EFT_EQUIPO_JF.sql   ADMIN    respaldo Data Pump -> bucket
  08_restauracion_datapump_restore_EFT_EQUIPO_JF.sql ADMIN restauración en SALUD360RESTORE
  07_validacion_antes_despues_EFT_EQUIPO_JF.sql ADMIN    valores DESPUÉS en RESTORE (= ANTES)

 Etapa 3 - Optimización
  09_permisos_monitoreo_EFT_EQUIPO_JF.sql       ADMIN    lectura de vistas de rendimiento
  10_optimizacion_antes_EFT_EQUIPO_JF.sql       OWNER_JF medición ANTES de Q1, Q2 y Q3
  11_optimizacion_indices_EFT_EQUIPO_JF.sql     OWNER_JF estadísticas + 5 índices de la EP2
  12_optimizacion_despues_EFT_EQUIPO_JF.sql     OWNER_JF medición DESPUÉS + equivalencia de Q2

 Etapa 4 - Seguridad y respaldo automático
  13_seguridad_usuarios_roles_auditoria_EFT_EQUIPO_JF.sql  por partes: auditoría, perfil,
                                                roles, usuarios, verificación y pruebas
  14_respaldo_automatico_fuera_horario_EFT_EQUIPO_JF.sql   por partes: tabla de control,
                                                procedimiento, tarea diaria 02:00,
                                                prueba y seguimiento

RESULTADOS PRINCIPALES (detalle en el informe)
  Carga ............. 142.020 filas = 142.020 esperadas, 0 rechazadas
  Respaldo .......... 4.976.640 bytes, MD5 ac8f2f4ca709f442efc7c65626545bd5
  Restauración ...... 37,5 s en SALUD360RESTORE, ANTES = DESPUÉS
  Optimización ...... Buffers: Q1 -19,3 %, Q2 -93,1 % (reescrita -94,0 %), Q3 -57,7 %
  Seguridad ......... lo prohibido falla (ORA-41900) y queda auditado (código 2004)
  Respaldo automático primera ejecución 17-12-2026 02:00:00, 59 s, SUCCEEDED

DOCUMENTOS RELACIONADOS
  Informe_EFT_Equipo_JF   informe técnico integrador (Anexo A: texto de los scripts)
  Runbook_EFT_Equipo_JF   procedimiento paso a paso para repetir todo
  bitacora_EFT_equipoJF   registro de cada ejecución con fecha, hora y resultado

=====================================================================
 DETALLE DE CADA SCRIPT
 (explicaciones que antes estaban en el encabezado de cada archivo)
=====================================================================

01_limpieza_csv_EFT_EQUIPO_JF.py
  Qué hace: Limpieza de los CSV de la EP3 para cargarlos en Oracle.
  Origen:  C:\ep3_export  (6 CSV generados por el script 01 de la EP3,
           exportados desde Oracle 21c, esquema de la EP2)
  Destino: carpeta datos_csv del EFT (los originales NO se modifican)

  Uso (desde la carpeta del EFT):
    python scripts\01_limpieza_csv_EFT_EQUIPO_JF.py C:\ep3_export datos_csv

02_usuario_propietario_EFT_EQUIPO_JF.sql
  Qué hace: Usuario propietario OWNER_JF.
  Conexión: ADMIN (Database Actions > SQL)
  Ejecutar con "Ejecutar script" (F5), NO con Ctrl+Enter.

  ADMIN se usa solo para administrar; los datos del caso quedan bajo
  OWNER_JF, igual que el usuario propietario de la EP1 (mínimo privilegio).
  IMPORTANTE: reemplazar la contraseña antes de ejecutar y no guardar
  este archivo con la contraseña real.

03_tablas_EFT_EQUIPO_JF.sql
  Qué hace: Las 6 tablas del caso (DDL de la EP2).
  Conexión: OWNER_JF (Database Actions > SQL)
  Ejecutar con "Ejecutar script" (F5), NO con Ctrl+Enter.

  Se reutiliza el DDL de la EP2 (scripts\ep2\00_instalacion_dataset_oracle_
  EP2_EQUIPO_JF.sql) con un único cambio en las columnas identidad:
    EP2: GENERATED ALWAYS AS IDENTITY
    EFT: GENERATED BY DEFAULT ON NULL AS IDENTITY

  Motivo del cambio:
   - El dataset de la EP2 se generó con DBMS_RANDOM; volver a ejecutar ese
     script produciría datos distintos y no se podría comparar con la EP2/EP3.
   - Por eso se cargan los CSV exportados en la EP3 (carpeta datos_csv), que
     conservan los identificadores originales de los que dependen las claves
     foráneas (pedidos -> clientes/tiendas, ítems -> pedidos/productos,
     pagos -> pedidos).
   - GENERATED ALWAYS no permite insertar valores en esas columnas (ORA-32795).
     BY DEFAULT ON NULL acepta el ID del CSV y lo genera solo si viene vacío.
   - Después de la carga se reajusta el inicio de cada identidad
     (START WITH LIMIT VALUE) para que no se repitan ID en inserciones nuevas.
   - La clave primaria sigue impidiendo ID duplicados y solo OWNER_JF puede
     escribir en estas tablas.

  Nombres de tablas, columnas, tipos de datos y claves foráneas: iguales a la EP2.
  Orden de creación: primero las tablas "padre" y luego las que las referencian.

04_validacion_carga_EFT_EQUIPO_JF.sql
  Qué hace: Ajuste de identidades y validación de la carga.
  Conexión: OWNER_JF (Database Actions > SQL)
  Ejecutar con "Ejecutar script" (F5), NO con Ctrl+Enter.

  Requisito: haber cargado los 6 CSV de datos_csv con "Carga de datos",
  en este orden: stores, customers, products, orders, order_items, payments
  (primero las tablas padre, luego las que tienen claves foráneas).

  Parte 1. Los CSV traen sus propios ID, así que el contador de cada
  identidad quedó en 1. START WITH LIMIT VALUE lo mueve al ID más alto
  cargado, para que una inserción nueva no choque con un ID existente.
  Parte 2. Conteo por tabla y total esperado: 142.020 filas.

05_credencial_object_storage_EFT_EQUIPO_JF.sql
  Qué hace: Credencial de la base para el bucket de respaldo.
  Conexión: ADMIN (Database Actions > SQL)

  El respaldo (Data Pump) lo ejecuta ADMIN, igual que en la EP1 el
  respaldo lo hacía el administrador: es una tarea de administración,
  no del dueño de los datos. Por eso la credencial queda en ADMIN.
  Se crea en SALUD360PROD (para exportar) y luego en SALUD360RESTORE
  (para importar).

  Bucket: respaldo-eft-salud360 (privado, Estándar, control de versiones
  activado, cifrado con clave gestionada por Oracle).
  La contraseña de la credencial es un token de autenticación de OCI
  (descripción: token-eft-datapump), no la contraseña de la cuenta.

  SEGURIDAD: el usuario y el token se piden como variables (:usuario_oci,
  :token_oci) para que el token no quede escrito en este archivo ni en el
  historial de SQL. Ejecutar el bloque con Ctrl+Enter y escribir los
  valores en la ventana que aparece.

06_respaldo_datapump_prod_EFT_EQUIPO_JF.sql
  Qué hace: Respaldo Data Pump de las 6 tablas al bucket.
  Conexión: ADMIN (Database Actions > SQL)
  Ejecutar el archivo completo con "Ejecutar script" (F5).

  La capa Always Free no permite restaurar desde las copias automáticas de
  OCI, por lo que el respaldo se hace con Data Pump (igual que expdp en la
  EP1) y se guarda FUERA de la base, en el bucket privado
  respaldo-eft-salud360 (con control de versiones).
  En la nube no se usa el cliente expdp: se usa el paquete DBMS_DATAPUMP,
  que genera el mismo tipo de archivo .dmp.

  Flujo:
    Parte 1. Valores "antes" (para comparar después en SALUD360RESTORE)
    Parte 2. Exportar OWNER_JF a DATA_PUMP_DIR (.dmp + .log)
    Parte 3. Revisar el log del respaldo
    Parte 4. Subir el .dmp y el .log al bucket (credencial CRED_RESPALDO_EFT)
    Parte 5. Comprobar que los archivos están en el bucket

  Alcance declarado: las 6 tablas del caso en el esquema OWNER_JF
  (EP2_STORES, EP2_CUSTOMERS, EP2_PRODUCTS, EP2_ORDERS, EP2_ORDER_ITEMS,
  EP2_PAYMENTS) con sus claves, restricciones e identidades.
  El filtro incluye SOLO esas 6 tablas (lista explícita). Quedan fuera las
  tablas que crean las herramientas de Database Actions en el esquema:
    DBTOOLS$EXECUTION_HISTORY (historial de la hoja SQL) y
    SDW$ERR$_EP2_* (registro de errores de "Carga de datos"; cada una tiene
    solo una fila de control, sin filas rechazadas: ver Parte 1).
  Versión 2 del script: la primera ejecución (06:56 UTC) incluyó por error
  las 6 tablas SDW$ERR$_*; se detectó al revisar el log y se corrigió el
  filtro. La versión anterior del respaldo queda en el bucket gracias al
  control de versiones.
  En la segunda ejecución (07:14 UTC) el control de filas rechazadas falló
  (ORA-00904) porque la columna se llama ORA_ERR_NUMBER$ (con $); se corrigió
  y se volvió a ejecutar solo esa consulta. El respaldo no se vio afectado.

  Nombre de archivos: backup_eft_equipoJF_AAAAMMDD (.dmp y .log).
  Se registra la duración del respaldo y, en el bucket, el tamaño y el
  checksum (MD5) de cada archivo como control de integridad.

07_validacion_antes_despues_EFT_EQUIPO_JF.sql
  Qué hace: Validación ANTES (PROD) y DESPUÉS (RESTORE).
  Conexión: ADMIN (Database Actions > SQL)
  Ejecutar el archivo completo con "Ejecutar script" (F5).

  Se ejecuta EXACTAMENTE igual en las dos bases:
    ANTES   -> en SALUD360PROD (origen del respaldo)
    DESPUÉS -> en SALUD360RESTORE (después de importar el respaldo)
  La primera consulta muestra en qué base se está ejecutando, para que cada
  captura quede identificada. Los resultados deben coincidir en las dos.

08_restauracion_datapump_restore_EFT_EQUIPO_JF.sql
  Qué hace: Restauración del respaldo en la base alternativa.
  Conexión: ADMIN en SALUD360RESTORE (revisar que la URL diga salud360restore)
  Ejecutar el archivo completo con "Ejecutar script" (F5).

  Requisitos: credencial CRED_RESPALDO_EFT creada en esta base (script 05)
  y respaldo backup_eft_equipoJF_20261215.dmp en el bucket (script 06).
  La restauración se hace en una base distinta a la de origen, por lo que no
  hay riesgo de sobrescribir PROD.

  Flujo:
    Parte 1. Descargar el .dmp del bucket e importarlo con Data Pump
             (se mide la duración de cada paso: insumo para el RTO observado)
    Parte 2. Control de integridad del archivo: MD5 del .dmp descargado
             comparado con el checksum que muestra el bucket
    Parte 3. Log de la importación
    Parte 4. Estado del destino después de restaurar (antes: 0 y 0)
  Después se ejecuta el script 07 en esta base (validación DESPUÉS).

09_permisos_monitoreo_EFT_EQUIPO_JF.sql
  Qué hace: Lectura de vistas de rendimiento para OWNER_JF.
  Conexión: ADMIN en SALUD360PROD. Ejecutar con "Ejecutar script" (F5).

  Igual que en la EP2 (script 00, parte 1): para medir planes de ejecución
  y lecturas lógicas, OWNER_JF necesita LEER 4 vistas de rendimiento.
  Solo lectura, sin rol DBA (mínimo privilegio).

10_optimizacion_antes_EFT_EQUIPO_JF.sql
  Qué hace: Optimización, medición ANTES de Q1, Q2 y Q3.
  Conexión: OWNER_JF en SALUD360PROD (requiere el script 09). Ejecutar el archivo completo con "Ejecutar script" (F5).

  Consultas: las mismas Q1, Q2 y Q3 de la EP2 (scripts\ep2\01 y 04).
  Único cambio: en la EP2 los filtros usaban SYSDATE - 30. Los datos se
  generaron el 17-10-2026 (último pedido y último pago: 2026-10-17), por lo
  que hoy SYSDATE - 30 no devolvería filas y la medición no serviría.
  Se usa la fecha de generación del dataset como fecha de referencia:
  DATE '2026-10-17' - 30. Así la ventana de 30 días tiene datos reales.
  La comparación válida es ANTES vs DESPUÉS dentro del EFT (misma fecha,
  mismos datos); los valores absolutos pueden diferir de la EP2.
  Cada consulta lleva una etiqueta /* EFT_Qn_FASE */ para encontrar sus
  métricas en V$SQL. Se ejecuta 2 veces: la primera carga la caché y la
  segunda es la que se compara.

  Estado inicial esperado: solo los índices de las claves primarias (6),
  igual que en la EP2 antes de optimizar.

11_optimizacion_indices_EFT_EQUIPO_JF.sql
  Qué hace: Optimización, estadísticas e índices de la EP2.
  Conexión: OWNER_JF en SALUD360PROD (después del script 10). Ejecutar el archivo completo con "Ejecutar script" (F5).

  Se aplican las optimizaciones de la EP2 (scripts\ep2\03):
    - estadísticas del optimizador del esquema;
    - 5 índices que cubren filtros y JOIN de Q1, Q2 y Q3.
  No se replica idx_ep2_cus_segment: en la EP2 se probó como ajuste que no
  debería ayudar (segment tiene pocos valores distintos).
  La reescritura de Q2 no crea objetos: se mide en el script 12.

12_optimizacion_despues_EFT_EQUIPO_JF.sql
  Qué hace: Optimización, medición DESPUÉS y comparación.
  Conexión: OWNER_JF en SALUD360PROD (después del script 11). Ejecutar el archivo completo con "Ejecutar script" (F5).

  Consultas: las mismas Q1, Q2 y Q3 de la EP2 (scripts\ep2\01 y 04).
  Único cambio: en la EP2 los filtros usaban SYSDATE - 30. Los datos se
  generaron el 17-10-2026 (último pedido y último pago: 2026-10-17), por lo
  que hoy SYSDATE - 30 no devolvería filas y la medición no serviría.
  Se usa la fecha de generación del dataset como fecha de referencia:
  DATE '2026-10-17' - 30. Así la ventana de 30 días tiene datos reales.
  La comparación válida es ANTES vs DESPUÉS dentro del EFT (misma fecha,
  mismos datos); los valores absolutos pueden diferir de la EP2.
  Cada consulta lleva una etiqueta /* EFT_Qn_FASE */ para encontrar sus
  métricas en V$SQL. Se ejecuta 2 veces: la primera carga la caché y la
  segunda es la que se compara.

  Q2 se mide dos veces: original (efecto de los índices) y reescrita con
  LEFT JOIN + GROUP BY (igual que en la EP2), más la verificación de que
  la reescritura devuelve exactamente los mismos datos.

13_seguridad_usuarios_roles_auditoria_EFT_EQUIPO_JF.sql
  Qué hace: Usuarios, roles, contraseñas, auditoría y cifrado.
  Modelo de acceso (continuidad con la EP1 y la EP3):
    ADMIN               administra la base (no es dueño de los datos)
    OWNER_JF            propietario del esquema del caso (script 02)
    APP_LECTURA_JF      aplicación de consulta     -> ROL_LECTURA_EFT_JF
    APP_ESCRITURA_JF    aplicación que registra    -> ROL_ESCRITURA_EFT_JF
                        pedidos y pagos (ejecutante)
    AUDITOR_JF          auditoría interna          -> ROL_AUDITOR_EFT_JF
  Nadie recibe DELETE ni DROP: borrar datos del caso solo lo puede hacer
  el propietario. Así se evita que una aplicación o un error humano
  elimine información (problema de continuidad 5.3 del caso).

  Cada parte se ejecuta por separado: se selecciona el bloque de la parte
  y se presiona "Ejecutar script" (F5). La conexión de cada parte está
  indicada en su encabezado.
  IMPORTANTE: las contraseñas se generan y guardan en el gestor de
  contraseñas. Se escriben solo en el editor al momento de ejecutar y
  este archivo se guarda siempre con el texto ESCRIBE_AQUI_LA_CONTRASEÑA.

14_respaldo_automatico_fuera_horario_EFT_EQUIPO_JF.sql
  Qué hace: Respaldo automático diario a las 02:00.
  Conexión: ADMIN (Database Actions > SQL)

  El respaldo del script 06 se ejecutó a mano. Aquí el mismo respaldo
  (Data Pump de las 6 tablas del caso + copia al bucket) queda programado
  con el programador de tareas de Oracle (DBMS_SCHEDULER) para correr
  todos los días a las 02:00, hora de Chile (America/Santiago).

  Por qué a las 02:00: el respaldo completo lee todas las tablas y usa
  CPU y disco. El horario de atención definido para el caso es de 09:00 a
  14:00 (EP3); respaldar dentro de ese horario competiría con la operación
  de las clínicas. A las 02:00 no hay atención y el respaldo no la afecta.
  Durante el día, la protección de los cambios recientes la dan la
  replicación y la alta disponibilidad (ver informe), no copias completas.

  Controles que agrega la automatización:
    - Nombre de archivo con fecha y hora: no se sobrescriben respaldos.
    - Si Data Pump no termina en estado COMPLETED, el procedimiento falla
      a propósito y la tarea queda registrada como fallida.
    - Reintento automático si la ejecución falla (RESTART_ON_FAILURE).
    - Tabla de control RESPALDO_EFT_CONTROL: una fila por ejecución con
      inicio, fin, archivo, tamaño y estado (también los errores).
    - Después de subir los archivos al bucket se borran de DATA_PUMP_DIR
      para no llenar el almacenamiento de la base.

  Cada parte se ejecuta por separado: seleccionar la parte y presionar F5.
