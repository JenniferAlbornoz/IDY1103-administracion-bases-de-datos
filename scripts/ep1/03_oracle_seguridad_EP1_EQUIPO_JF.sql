-- ============================================================
-- EP1 · IDY1103 · Equipo JF · Script 03: políticas de seguridad y buenas prácticas en Oracle (ítem C)
-- Detalle: README_scripts_EP1_EQUIPO_JF.txt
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


-- ------------------------------------------------------------
-- C.2 - Auditoría nativa de Oracle
-- Ejecutar conectada como SYS.
-- A diferencia de MongoDB (donde se insertaron registros
-- manualmente), Oracle genera estos registros de forma
-- automática para cada acción que ocurra desde este punto.
-- ------------------------------------------------------------
AUDIT SESSION;  -- registra login/logout de cualquier usuario

AUDIT SELECT, INSERT, UPDATE, DELETE
  ON OWNER_EP1_EQUIPO_JF.CLIENTES_EP1_EQUIPO_JF BY ACCESS;
AUDIT SELECT, INSERT, UPDATE, DELETE
  ON OWNER_EP1_EQUIPO_JF.PEDIDOS_EP1_EQUIPO_JF BY ACCESS;
AUDIT SELECT, INSERT, UPDATE, DELETE
  ON OWNER_EP1_EQUIPO_JF.PAGOS_EP1_EQUIPO_JF BY ACCESS;

-- Verificación de registros capturados (ejecutar después de que
-- los usuarios operativos hayan hecho consultas/pruebas)
SELECT username, action_name, obj_name, returncode, timestamp
FROM dba_audit_trail
WHERE username LIKE '%EP1_EQUIPO_JF%'
ORDER BY timestamp;
-- returncode = 0   -> acción exitosa/permitida
-- returncode <> 0  -> acción denegada (ej: 2004)


-- ------------------------------------------------------------
-- C.3 - Cifrado (documentación de limitación real)
-- ------------------------------------------------------------
-- Diagnóstico: confirmar que los servicios de cifrado existen
-- en la instalación:
SELECT network_service_banner FROM v$session_connect_info
WHERE sid = (SELECT sid FROM v$mystat WHERE rownum = 1);
-- Resultado: confirma presencia de "Encryption service" y
-- "Crypto-checksumming service" en el banner de Oracle Net.

-- Intento de activación: Native Network Encryption.
-- Archivo editado (fuera de SQL, a nivel de sistema operativo):
--   C:\app\Jennifer\product\21c\homes\OraDB21Home1\network\admin\sqlnet.ora
--
-- Líneas agregadas al final del archivo:
--   SQLNET.ENCRYPTION_SERVER = REQUIRED
--   SQLNET.ENCRYPTION_TYPES_SERVER = (AES256)
--   SQLNET.CRYPTO_CHECKSUM_SERVER = REQUIRED
--   SQLNET.CRYPTO_CHECKSUM_TYPES_SERVER = (SHA256)
--
-- Limitación encontrada: el servicio de Windows del Listener
-- (OracleOraDB21Home1TNSListener) no pudo iniciarse en esta
-- instalación de tipo "Software Only" (error: "no se puede
-- encontrar el archivo"), impidiendo la activación efectiva del
-- cifrado de red sin una reconfiguración más profunda del
-- listener, que excede el alcance de este ejercicio.
--
-- Control compensatorio: todas las conexiones se realizan en un
-- entorno de laboratorio local (localhost), sin exposición a
-- red externa.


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
