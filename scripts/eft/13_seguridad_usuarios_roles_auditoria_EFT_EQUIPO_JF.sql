-- ============================================================
-- EFT · IDY1103 · Equipo JF · Script 13: usuarios, roles, contraseñas, auditoría y cifrado
-- Base: SALUD360PROD · Cada parte indica su conexión · Ejecutar cada parte por separado con F5
-- Escribir las contraseñas solo al ejecutar; el archivo se guarda con ESCRIBE_AQUI_LA_CONTRASEÑA
-- Detalle: README_scripts_EFT_EQUIPO_JF.txt
-- ============================================================


-- ============================================================
-- PARTE 1 - Políticas de auditoría unificada
-- Conexión: ADMIN en SALUD360PROD
-- Se crean primero, para que la creación de usuarios y roles de la
-- parte 2 también quede registrada en la auditoría.
-- ============================================================

-- 1.1 Cambios en cuentas y privilegios (quién crea usuarios o da permisos)
CREATE AUDIT POLICY pol_eft_cuentas_jf
  ACTIONS CREATE USER, ALTER USER, DROP USER,
          CREATE ROLE, DROP ROLE, GRANT, REVOKE;

-- 1.2 Acciones sobre los datos del caso (lectura de datos personales
--     de clientes y cualquier cambio en pedidos, ítems y pagos)
CREATE AUDIT POLICY pol_eft_datos_jf
  ACTIONS SELECT ON owner_jf.ep2_customers,
          INSERT ON owner_jf.ep2_orders,
          UPDATE ON owner_jf.ep2_orders,
          DELETE ON owner_jf.ep2_orders,
          INSERT ON owner_jf.ep2_order_items,
          UPDATE ON owner_jf.ep2_order_items,
          DELETE ON owner_jf.ep2_order_items,
          INSERT ON owner_jf.ep2_payments,
          UPDATE ON owner_jf.ep2_payments,
          DELETE ON owner_jf.ep2_payments;

-- 1.3 Activación (registra acciones exitosas y también las rechazadas)
AUDIT POLICY pol_eft_cuentas_jf;
AUDIT POLICY pol_eft_datos_jf;

-- Verificación: deben aparecer las 2 políticas activas
SELECT policy_name, enabled_option, entity_name, success, failure
FROM   audit_unified_enabled_policies
WHERE  policy_name LIKE 'POL_EFT%'
ORDER  BY policy_name;


-- ============================================================
-- PARTE 2 - Perfil de contraseñas, roles y usuarios
-- Conexión: ADMIN en SALUD360PROD
-- ============================================================

-- 2.1 Perfil de contraseñas (mismos criterios que el perfil de la EP1).
--     La complejidad la exige la función CLOUD_VERIFY_FUNCTION que
--     Autonomous Database aplica por defecto: mínimo 12 caracteres,
--     mayúscula, minúscula y número, y sin el nombre del usuario.
CREATE PROFILE prf_usuarios_eft_jf LIMIT
  FAILED_LOGIN_ATTEMPTS 3     -- bloqueo tras 3 intentos fallidos
  PASSWORD_LOCK_TIME    1     -- cuenta bloqueada 1 día
  PASSWORD_LIFE_TIME    90    -- cambio obligatorio cada 90 días
  PASSWORD_GRACE_TIME   7     -- 7 días de aviso antes de expirar
  PASSWORD_REUSE_TIME   365   -- no repetir una contraseña en 1 año
  PASSWORD_REUSE_MAX    5;    -- ni ninguna de las últimas 5

-- 2.2 Roles: los permisos se dan al rol y el rol al usuario
CREATE ROLE rol_lectura_eft_jf;
CREATE ROLE rol_escritura_eft_jf;
CREATE ROLE rol_auditor_eft_jf;

-- Lectura: solo SELECT sobre las 6 tablas del caso
GRANT SELECT ON owner_jf.ep2_stores      TO rol_lectura_eft_jf;
GRANT SELECT ON owner_jf.ep2_customers   TO rol_lectura_eft_jf;
GRANT SELECT ON owner_jf.ep2_products    TO rol_lectura_eft_jf;
GRANT SELECT ON owner_jf.ep2_orders      TO rol_lectura_eft_jf;
GRANT SELECT ON owner_jf.ep2_order_items TO rol_lectura_eft_jf;
GRANT SELECT ON owner_jf.ep2_payments    TO rol_lectura_eft_jf;

-- Escritura: hereda la lectura y además registra pedidos, ítems y pagos.
-- Sin DELETE: un pedido se anula cambiando su estado, no se borra.
GRANT rol_lectura_eft_jf TO rol_escritura_eft_jf;
GRANT INSERT, UPDATE ON owner_jf.ep2_orders      TO rol_escritura_eft_jf;
GRANT INSERT, UPDATE ON owner_jf.ep2_order_items TO rol_escritura_eft_jf;
GRANT INSERT, UPDATE ON owner_jf.ep2_payments    TO rol_escritura_eft_jf;

-- Auditor: lee los datos para contrastarlos y lee el registro de
-- auditoría (rol AUDIT_VIEWER de Oracle: solo lectura del registro,
-- no puede crear, cambiar ni borrar políticas).
GRANT rol_lectura_eft_jf TO rol_auditor_eft_jf;
GRANT audit_viewer       TO rol_auditor_eft_jf;

-- 2.3 Usuarios (reemplazar cada contraseña por la generada en el gestor)
CREATE USER app_lectura_jf   IDENTIFIED BY "ESCRIBE_AQUI_LA_CONTRASEÑA"
  PROFILE prf_usuarios_eft_jf;
CREATE USER app_escritura_jf IDENTIFIED BY "ESCRIBE_AQUI_LA_CONTRASEÑA"
  PROFILE prf_usuarios_eft_jf;
CREATE USER auditor_jf       IDENTIFIED BY "ESCRIBE_AQUI_LA_CONTRASEÑA"
  PROFILE prf_usuarios_eft_jf;

-- El propietario también queda bajo el perfil de contraseñas
ALTER USER owner_jf PROFILE prf_usuarios_eft_jf;

-- Solo conectarse; no pueden crear tablas ni otros objetos
GRANT CREATE SESSION TO app_lectura_jf, app_escritura_jf, auditor_jf;

GRANT rol_lectura_eft_jf   TO app_lectura_jf;
GRANT rol_escritura_eft_jf TO app_escritura_jf;
GRANT rol_auditor_eft_jf   TO auditor_jf;

-- 2.4 Acceso a Database Actions para las pruebas de la parte 4
BEGIN
  ORDS_ADMIN.ENABLE_SCHEMA(p_enabled => TRUE, p_schema => 'APP_LECTURA_JF',
    p_url_mapping_type => 'BASE_PATH', p_url_mapping_pattern => 'app_lectura_jf',
    p_auto_rest_auth => TRUE);
  ORDS_ADMIN.ENABLE_SCHEMA(p_enabled => TRUE, p_schema => 'APP_ESCRITURA_JF',
    p_url_mapping_type => 'BASE_PATH', p_url_mapping_pattern => 'app_escritura_jf',
    p_auto_rest_auth => TRUE);
  ORDS_ADMIN.ENABLE_SCHEMA(p_enabled => TRUE, p_schema => 'AUDITOR_JF',
    p_url_mapping_type => 'BASE_PATH', p_url_mapping_pattern => 'auditor_jf',
    p_auto_rest_auth => TRUE);
  COMMIT;
END;
/


-- ============================================================
-- PARTE 3 - Verificación del modelo de acceso
-- Conexión: ADMIN en SALUD360PROD
-- ============================================================

-- 3.1 Usuarios del caso, estado de la cuenta y perfil asignado
SELECT username, account_status, profile, created
FROM   dba_users
WHERE  username IN ('OWNER_JF','APP_LECTURA_JF','APP_ESCRITURA_JF','AUDITOR_JF')
ORDER  BY username;

-- 3.2 Reglas del perfil de contraseñas
SELECT resource_name, limit
FROM   dba_profiles
WHERE  profile = 'PRF_USUARIOS_EFT_JF'
AND    resource_type = 'PASSWORD'
ORDER  BY resource_name;

-- 3.3 Qué rol tiene cada usuario y qué rol hereda cada rol
SELECT grantee, granted_role
FROM   dba_role_privs
WHERE  grantee IN ('APP_LECTURA_JF','APP_ESCRITURA_JF','AUDITOR_JF',
                   'ROL_ESCRITURA_EFT_JF','ROL_AUDITOR_EFT_JF')
ORDER  BY grantee, granted_role;

-- 3.4 Matriz de permisos sobre las tablas del caso (por rol)
SELECT grantee AS rol, table_name AS tabla,
       LISTAGG(privilege, ', ') WITHIN GROUP (ORDER BY privilege) AS permisos
FROM   dba_tab_privs
WHERE  owner = 'OWNER_JF'
AND    grantee LIKE 'ROL\_%\_EFT\_JF' ESCAPE '\'
GROUP  BY grantee, table_name
ORDER  BY grantee, table_name;

-- 3.5 Privilegios de sistema de los usuarios (solo CREATE SESSION)
SELECT grantee, privilege
FROM   dba_sys_privs
WHERE  grantee IN ('APP_LECTURA_JF','APP_ESCRITURA_JF','AUDITOR_JF')
ORDER  BY grantee;

-- 3.6 Cifrado de los datos en reposo: en la EP1 (Oracle local) el
--     cifrado quedó como limitación; en Autonomous Database todos los
--     espacios de tablas están cifrados (TDE) sin configuración extra.
SELECT tablespace_name, encrypted
FROM   dba_tablespaces
ORDER  BY tablespace_name;


-- ============================================================
-- PARTE 4 - Pruebas de acceso permitido y denegado
-- Cada bloque se ejecuta conectada con el usuario indicado
-- (cerrar sesión de ADMIN y entrar a Database Actions con ese usuario).
-- En la versión 26ai, la falta de un permiso sobre una tabla se informa
-- con ORA-41900 ("Falta el privilegio ... en ..."), que indica el
-- privilegio y la tabla exactos; en versiones anteriores era ORA-01031.
-- Las pruebas usan WHERE 1=0: si el permiso existe, no cambia ninguna
-- fila; si no existe, Oracle rechaza la sentencia antes de ejecutarla.
-- ============================================================

-- 4.1 Conexión: APP_LECTURA_JF
SELECT USER AS usuario, SYSTIMESTAMP AS momento FROM dual;
-- Permitido: leer
SELECT COUNT(*) AS clientes FROM owner_jf.ep2_customers;      -- esperado: 5000
-- Denegado: registrar un pago                               -- esperado: ORA-41900
INSERT INTO owner_jf.ep2_payments
  SELECT * FROM owner_jf.ep2_payments WHERE 1 = 0;
-- Denegado: ver los usuarios de la base                      -- esperado: ORA-00942
SELECT username FROM dba_users;

-- 4.2 Conexión: APP_ESCRITURA_JF
SELECT USER AS usuario, SYSTIMESTAMP AS momento FROM dual;
-- Permitido: leer, registrar y actualizar (0 filas por WHERE 1=0)
SELECT COUNT(*) AS pedidos FROM owner_jf.ep2_orders;          -- esperado: 20000
INSERT INTO owner_jf.ep2_payments
  SELECT * FROM owner_jf.ep2_payments WHERE 1 = 0;            -- esperado: 0 filas
UPDATE owner_jf.ep2_orders SET status = status WHERE 1 = 0;   -- esperado: 0 filas
-- Denegado: borrar pagos                                     -- esperado: ORA-41900
DELETE FROM owner_jf.ep2_payments WHERE 1 = 0;
ROLLBACK;

-- 4.3 Conexión: AUDITOR_JF
SELECT USER AS usuario, SYSTIMESTAMP AS momento FROM dual;
-- Permitido: leer los datos
SELECT COUNT(*) AS pagos FROM owner_jf.ep2_payments;          -- esperado: 15000
-- Denegado: modificar datos                                  -- esperado: ORA-41900
UPDATE owner_jf.ep2_orders SET status = status WHERE 1 = 0;
-- Permitido: leer el registro de auditoría desde la creación de los
-- usuarios del caso (parte 2) hasta las pruebas de la parte 4.
-- Deben aparecer la creación de usuarios y roles y los intentos
-- rechazados (return_code 2004 = privilegio insuficiente, el mismo
-- código que registró la auditoría de la EP1).
SELECT TO_CHAR(event_timestamp, 'DD-MM-YYYY HH24:MI:SS') AS momento_utc,
       dbusername, action_name, object_schema, object_name,
       return_code, unified_audit_policies
FROM   unified_audit_trail
WHERE  unified_audit_policies LIKE '%POL_EFT%'
AND    event_timestamp >= (SELECT MIN(created) - INTERVAL '2' MINUTE
                           FROM   all_users
                           WHERE  username IN ('APP_LECTURA_JF','APP_ESCRITURA_JF','AUDITOR_JF'))
ORDER  BY event_timestamp;

-- Resumen para el informe: acciones permitidas (0) y rechazadas (2004)
SELECT dbusername, action_name, return_code, COUNT(*) AS veces
FROM   unified_audit_trail
WHERE  unified_audit_policies LIKE '%POL_EFT%'
AND    event_timestamp >= (SELECT MIN(created) - INTERVAL '2' MINUTE
                           FROM   all_users
                           WHERE  username IN ('APP_LECTURA_JF','APP_ESCRITURA_JF','AUDITOR_JF'))
GROUP  BY dbusername, action_name, return_code
ORDER  BY dbusername, action_name;
