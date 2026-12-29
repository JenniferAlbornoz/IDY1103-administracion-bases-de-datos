-- ============================================================
-- EP1 corregido en la EP2 · IDY1103 · Equipo JF · Script 02: pruebas de acceso permitido y denegado
-- Una conexión de SQL Developer por usuario (localhost:1521, servicio sys)
-- Detalle: README_scripts_EP2_EQUIPO_JF.txt
-- ============================================================


-- ------------------------------------------------------------
-- PRUEBA 1 - APP_USER_1_EP1_EQUIPO_JF (solo lectura)
-- Conectar con usuario APP_USER_1_EP1_EQUIPO_JF / password
-- ------------------------------------------------------------

-- 1.1 - PERMITIDO: lectura de las 3 tablas y la vista
SELECT * FROM OWNER_EP1_EQUIPO_JF.CLIENTES_EP1_EQUIPO_JF;
SELECT * FROM OWNER_EP1_EQUIPO_JF.PEDIDOS_EP1_EQUIPO_JF;
SELECT * FROM OWNER_EP1_EQUIPO_JF.PAGOS_EP1_EQUIPO_JF;
SELECT * FROM OWNER_EP1_EQUIPO_JF.VW_RESUMEN_PEDIDOS_EP1_EQUIPO_JF;

-- 1.2 - DENEGADO: no tiene permiso de escritura
INSERT INTO OWNER_EP1_EQUIPO_JF.CLIENTES_EP1_EQUIPO_JF
VALUES (4, 'Intento no autorizado', 'hack@test.cl');
-- Resultado esperado: ORA-01031: insufficient privileges
-- (en el registro de auditoría queda con returncode 2004)


-- ------------------------------------------------------------
-- PRUEBA 2 - APP_USER_2_EP1_EQUIPO_JF (lectura + escritura
-- controlada en PEDIDOS y PAGOS)
-- Conectar con usuario APP_USER_2_EP1_EQUIPO_JF / password
-- ------------------------------------------------------------

-- 2.1 - PERMITIDO: lectura de todo
SELECT * FROM OWNER_EP1_EQUIPO_JF.CLIENTES_EP1_EQUIPO_JF;
SELECT * FROM OWNER_EP1_EQUIPO_JF.PEDIDOS_EP1_EQUIPO_JF;
SELECT * FROM OWNER_EP1_EQUIPO_JF.PAGOS_EP1_EQUIPO_JF;

-- 2.2 - PERMITIDO: escritura en pedidos y pagos
INSERT INTO OWNER_EP1_EQUIPO_JF.PEDIDOS_EP1_EQUIPO_JF
VALUES (103, 3, SYSDATE, 25990);
UPDATE OWNER_EP1_EQUIPO_JF.PAGOS_EP1_EQUIPO_JF
SET monto = 46990 WHERE id = 1000;

-- 2.3 - DENEGADO: no puede eliminar estructura
DROP TABLE OWNER_EP1_EQUIPO_JF.CLIENTES_EP1_EQUIPO_JF;
-- Resultado esperado: ORA-01031: insufficient privileges

-- 2.4 - DENEGADO: no tiene privilegios administrativos
CREATE USER HACKER_TEST IDENTIFIED BY password;
-- Resultado esperado: ORA-01031: insufficient privileges

-- 2.5 - DENEGADO: ROL_WRITE no tiene escritura sobre CLIENTES
-- (datos personales). WHERE 1 = 0 evita modificar datos.
UPDATE OWNER_EP1_EQUIPO_JF.CLIENTES_EP1_EQUIPO_JF
SET id = id WHERE 1 = 0;
-- Resultado esperado: ORA-01031: insufficient privileges
-- (en el registro de auditoría queda con returncode 2004)

-- 2.6 - PERMITIDO: escritura sobre PEDIDOS sin cambiar datos
UPDATE OWNER_EP1_EQUIPO_JF.PEDIDOS_EP1_EQUIPO_JF
SET id = id WHERE 1 = 0;
ROLLBACK;
-- Resultado esperado: 0 filas actualizadas
-- (en el registro de auditoría queda con returncode 0)


-- ------------------------------------------------------------
-- PRUEBA 3 - AUDITOR_EP1_EQUIPO_JF (solo auditoría)
-- Conectar con usuario AUDITOR_EP1_EQUIPO_JF / password
-- ------------------------------------------------------------

-- 3.1 - PERMITIDO: consulta al diccionario de datos
SELECT username FROM ALL_USERS WHERE username LIKE '%EP1_EQUIPO_JF%';

-- 3.2 - DENEGADO: no puede modificar datos de negocio
UPDATE OWNER_EP1_EQUIPO_JF.PAGOS_EP1_EQUIPO_JF
SET monto = 0 WHERE id = 1000;
-- Resultado esperado: ORA-01031: insufficient privileges

-- 3.3 - DENEGADO: no tiene SELECT sobre tablas de negocio.
-- A diferencia de MongoDB, Oracle no revela que el objeto existe:
SELECT * FROM OWNER_EP1_EQUIPO_JF.CLIENTES_EP1_EQUIPO_JF;
-- Resultado esperado: ORA-00942: table or view does not exist

-- 3.4 - PERMITIDO: consulta del registro de auditoría
SELECT username, action_name, obj_name, returncode,
       TO_CHAR(timestamp,'DD-MM-YY HH24:MI:SS') AS fecha
FROM dba_audit_trail
ORDER BY timestamp;


-- ------------------------------------------------------------
-- PRUEBA 4 - Login fallido (desde CMD, UN SOLO intento)
-- El perfil de seguridad bloquea la cuenta al 3er intento fallido.
-- ------------------------------------------------------------
--   sqlplus APP_USER_1_EP1_EQUIPO_JF/password@localhost:1521/sys
-- Resultado esperado: ORA-01017: invalid username/password; logon denied
-- Cerrar la ventana con Ctrl+C sin ingresar otras credenciales.
-- En el registro de auditoría queda: LOGON con returncode 1017.
