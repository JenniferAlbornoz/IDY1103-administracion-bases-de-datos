-- ============================================================
-- EP1 corregido en la EP2 · IDY1103 · Equipo JF · Script 03: políticas de seguridad en Oracle
-- Detalle: README_scripts_EP2_EQUIPO_JF.txt
-- ============================================================

-- ------------------------------------------------------------
-- C.1 - Políticas de contraseña (perfil de seguridad)
-- Ejecutar conectada como SYS.
-- Oracle sí permite implementar expiración y bloqueo de forma
-- nativa, a diferencia de MongoDB Community.
-- ------------------------------------------------------------
CREATE PROFILE PERFIL_SEGURO_EP1_EQUIPO_JF LIMIT
  PASSWORD_LIFE_TIME 90        -- expiración cada 90 días
  FAILED_LOGIN_ATTEMPTS 3      -- bloqueo tras 3 intentos fallidos
  PASSWORD_LOCK_TIME 1         -- cuenta bloqueada 1 día
  PASSWORD_REUSE_TIME 365;     -- no reutilizar contraseña por 1 año

ALTER USER APP_ADMIN_EP1_EQUIPO_JF PROFILE PERFIL_SEGURO_EP1_EQUIPO_JF;
ALTER USER APP_USER_1_EP1_EQUIPO_JF PROFILE PERFIL_SEGURO_EP1_EQUIPO_JF;
ALTER USER APP_USER_2_EP1_EQUIPO_JF PROFILE PERFIL_SEGURO_EP1_EQUIPO_JF;
ALTER USER AUDITOR_EP1_EQUIPO_JF PROFILE PERFIL_SEGURO_EP1_EQUIPO_JF;

-- Verificación
SELECT username, profile, account_status
FROM dba_users WHERE username LIKE '%EP1_EQUIPO_JF%';

-- Si una cuenta quedara bloqueada por intentos fallidos:
-- ALTER USER APP_USER_1_EP1_EQUIPO_JF ACCOUNT UNLOCK;


-- ------------------------------------------------------------
-- C.2 - Auditoría nativa de Oracle
-- Ejecutar conectada como SYS.
-- A diferencia de MongoDB (donde se insertaron registros
-- manualmente), Oracle genera estos registros de forma
-- automática para cada acción que ocurra desde este punto.
-- ------------------------------------------------------------
AUDIT SESSION;  -- registra login/logout de cualquier usuario,
                -- tanto exitosos como fallidos

AUDIT SELECT, INSERT, UPDATE, DELETE
  ON OWNER_EP1_EQUIPO_JF.CLIENTES_EP1_EQUIPO_JF BY ACCESS;
AUDIT SELECT, INSERT, UPDATE, DELETE
  ON OWNER_EP1_EQUIPO_JF.PEDIDOS_EP1_EQUIPO_JF BY ACCESS;
AUDIT SELECT, INSERT, UPDATE, DELETE
  ON OWNER_EP1_EQUIPO_JF.PAGOS_EP1_EQUIPO_JF BY ACCESS;

-- Nota: la auditoría es local a cada contenedor. Las consultas de
-- verificación deben ejecutarse DENTRO de la PDB; si se ejecutan en
-- CDB$ROOT el resultado sale vacío. Posicionarse con:
ALTER SESSION SET CONTAINER = SYS;

-- Verificación de auditoría activa (ejecutar como SYS en la PDB)
SELECT * FROM dba_stmt_audit_opts;
SELECT * FROM dba_obj_audit_opts WHERE owner = 'OWNER_EP1_EQUIPO_JF';

-- ------------------------------------------------------------
-- C.2.1 - Evidencia ampliada de auditoría
-- ------------------------------------------------------------
-- (a) Login fallido. Ejecutar desde CMD, UN SOLO intento
--     (el perfil bloquea la cuenta al tercer intento fallido):
--       sqlplus APP_USER_1_EP1_EQUIPO_JF/password@localhost:1521/sys
--     Resultado: ORA-01017: invalid username/password; logon denied
--     Cerrar la ventana con Ctrl+C sin ingresar otras credenciales.
--
-- (b) Operaciones de APP_USER_2 (ver script 02, prueba 2): SELECT
--     permitido, UPDATE permitido sobre PEDIDOS y UPDATE denegado
--     sobre CLIENTES.
--
-- (c) Consulta del registro por el auditor. Conectar como
--     AUDITOR_EP1_EQUIPO_JF (ROL_AUDIT) y ejecutar:
SELECT username, action_name, obj_name, returncode,
       TO_CHAR(timestamp,'DD-MM-YY HH24:MI:SS') AS fecha
FROM dba_audit_trail
ORDER BY timestamp;

-- Solo los eventos del día:
-- SELECT username, action_name, obj_name, returncode,
--        TO_CHAR(timestamp,'DD-MM-YY HH24:MI:SS') AS fecha
-- FROM dba_audit_trail
-- WHERE timestamp >= TRUNC(SYSDATE)
-- ORDER BY timestamp;

-- Cómo leer el registro:
--   username     -> quién realizó la acción
--   action_name  -> qué hizo (LOGON, LOGOFF, SELECT, INSERT, UPDATE;
--                   LOGOFF BY CLEANUP = sesión cerrada por Oracle)
--   obj_name     -> sobre qué objeto (null en conexiones)
--   returncode   -> 0    acción exitosa
--                   1017 contraseña incorrecta (login fallido)
--                   2004 acción denegada por falta de permiso
--                   904  error de sintaxis (identificador inválido)
--   timestamp    -> cuándo ocurrió


-- ------------------------------------------------------------
-- C.3 - Cifrado de red (Native Network Encryption)
-- ------------------------------------------------------------
-- Diagnóstico inicial: confirmar que los servicios de cifrado
-- existen en la instalación:
SELECT network_service_banner FROM v$session_connect_info
WHERE sid = SYS_CONTEXT('USERENV','SID');
-- Antes de la configuración: el banner solo lista los servicios
-- "Encryption service" y "Crypto-checksumming service", sin
-- adaptadores (no hay cifrado activo).

-- PRIMER INTENTO (sin efecto): se editó el sqlnet.ora de un Oracle
-- Home distinto al que usa la base de datos:
--   C:\app\Jennifer\product\21c\homes\OraDB21Home1\network\admin\sqlnet.ora
-- Esa instalación es de tipo "Software Only": su servicio de
-- listener no estaba operativo, por lo que el cambio no se aplicó
-- a las conexiones reales.
--
-- CORRECCIÓN: identificar qué Oracle Home atiende realmente las
-- conexiones.
--   Desde CMD:   lsnrctl status
--   -> "Archivo de parámetros del Listener" apunta a:
--      C:\Oracle\homes\OraDB21Home2\network\admin\listener.ora
--   Conclusión: el Home en uso es OraDB21Home2, y su carpeta de
--   configuración (network\admin) contiene listener.ora, sqlnet.ora
--   y tnsnames.ora.
--
-- Archivo correcto (editar con el Bloc de notas ejecutado como
-- administrador):
--   C:\Oracle\homes\OraDB21Home2\network\admin\sqlnet.ora
--
-- Líneas agregadas al final del archivo:
--   SQLNET.ENCRYPTION_SERVER = REQUIRED
--   SQLNET.ENCRYPTION_TYPES_SERVER = (AES256)
--   SQLNET.CRYPTO_CHECKSUM_SERVER = REQUIRED
--   SQLNET.CRYPTO_CHECKSUM_TYPES_SERVER = (SHA256)
--
-- sqlnet.ora se lee en cada conexión nueva: basta con cerrar y
-- volver a abrir la conexión en SQL Developer (no hay que
-- reiniciar el listener ni la base).
--
-- Verificación (conexión nueva, cualquier usuario):
SELECT network_service_banner FROM v$session_connect_info
WHERE sid = SYS_CONTEXT('USERENV','SID');
-- Resultado esperado: aparecen las líneas
--   "AES256 Encryption service adapter ..."
--   "SHA256 Crypto-checksumming service adapter ..."
-- Con REQUIRED, el servidor rechaza conexiones que no puedan
-- cifrarse.
--
-- Limitación: este cifrado protege los datos en tránsito. El
-- cifrado en reposo (TDE) no está implementado; queda como mejora
-- futura.


-- ------------------------------------------------------------
-- C.4 - Respaldo y monitoreo
-- ------------------------------------------------------------

-- Paso previo (ejecutar como SYS): crear directorio lógico y
-- otorgar permisos, necesario para poder ejecutar expdp.
CREATE OR REPLACE DIRECTORY DIR_BACKUP_JF
  AS 'C:\Users\Jennifer\Desktop\backup_oracle_jf';
GRANT READ, WRITE ON DIRECTORY DIR_BACKUP_JF TO OWNER_EP1_EQUIPO_JF;

-- Respaldo real con Data Pump (ejecutar desde CMD, no SQL Developer):
-- expdp OWNER_EP1_EQUIPO_JF/password@localhost:1521/sys ^
--   DIRECTORY=DIR_BACKUP_JF ^
--   DUMPFILE=backup_ep1_equipo_jf.dmp ^
--   LOGFILE=backup_ep1_equipo_jf.log ^
--   SCHEMAS=OWNER_EP1_EQUIPO_JF

-- Pendiente (mejora): probar la restauración con impdp y medir el
-- tiempo de recuperación.

-- Monitoreo básico (ejecutar como SYS):

-- Tamaño del esquema
SELECT SUM(bytes)/1024/1024 AS tamano_mb
FROM dba_segments WHERE owner = 'OWNER_EP1_EQUIPO_JF';

-- Sesiones/conexiones activas
SELECT username, status, machine
FROM v$session WHERE username LIKE '%EP1_EQUIPO_JF%';

-- Verificación de objetos creados (tablas, vista, índices)
SELECT object_name, object_type
FROM dba_objects WHERE owner = 'OWNER_EP1_EQUIPO_JF'
ORDER BY object_type;
