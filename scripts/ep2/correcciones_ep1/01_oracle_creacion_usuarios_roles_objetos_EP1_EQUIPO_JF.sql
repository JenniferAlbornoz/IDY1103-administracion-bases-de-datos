-- ============================================================
-- EP1 corregido en la EP2 · IDY1103 · Equipo JF · Script 01: esquema, usuarios, roles, objetos y datos
-- Detalle: README_scripts_EP2_EQUIPO_JF.txt
-- ============================================================

-- ------------------------------------------------------------
-- Prerequisito de entorno: esta instalación usa arquitectura
-- multitenant (CDB/PDB). Antes de crear cualquier objeto, hay
-- que estar posicionada dentro de la PDB correspondiente.
-- Ejecutar conectada como SYS AS SYSDBA (o SYS con OS auth).
-- ------------------------------------------------------------
ALTER SESSION SET CONTAINER = SYS;
-- Nota: si la PDB apareciera como MOUNTED en "SHOW PDBS", abrirla
-- primero con: ALTER PLUGGABLE DATABASE SYS OPEN;
-- (ORA-01109 "database not open" indica una PDB cerrada). Para que
-- quede abierta tras reiniciar el servicio:
--   ALTER PLUGGABLE DATABASE SYS SAVE STATE;

-- ------------------------------------------------------------
-- A.1 - Creación del esquema/usuario propietario
-- ------------------------------------------------------------
CREATE USER OWNER_EP1_EQUIPO_JF IDENTIFIED BY password
  DEFAULT TABLESPACE USERS
  TEMPORARY TABLESPACE TEMP
  QUOTA UNLIMITED ON USERS;

GRANT CONNECT, RESOURCE TO OWNER_EP1_EQUIPO_JF;
-- CREATE VIEW no está incluido en RESOURCE, se otorga aparte:
GRANT CREATE VIEW TO OWNER_EP1_EQUIPO_JF;

-- Verificación
SELECT username, account_status, default_tablespace
FROM dba_users WHERE username = 'OWNER_EP1_EQUIPO_JF';

-- ------------------------------------------------------------
-- A.2 - Creación de los 4 usuarios operativos obligatorios
-- No requieren tablespace/quota propios: no van a crear objetos,
-- solo acceden a los objetos de OWNER mediante roles.
-- ------------------------------------------------------------
CREATE USER APP_ADMIN_EP1_EQUIPO_JF IDENTIFIED BY password;
CREATE USER APP_USER_1_EP1_EQUIPO_JF IDENTIFIED BY password;
CREATE USER APP_USER_2_EP1_EQUIPO_JF IDENTIFIED BY password;
CREATE USER AUDITOR_EP1_EQUIPO_JF IDENTIFIED BY password;

GRANT CONNECT TO APP_ADMIN_EP1_EQUIPO_JF;
GRANT CONNECT TO APP_USER_1_EP1_EQUIPO_JF;
GRANT CONNECT TO APP_USER_2_EP1_EQUIPO_JF;
GRANT CONNECT TO AUDITOR_EP1_EQUIPO_JF;
-- Nota: APP_ADMIN solo recibe CONNECT (sin rol DBA ni privilegios
-- de sistema). Un rol de administración acotado a las tres tablas
-- (por ejemplo SELECT y ALTER) queda propuesto como mejora.

-- ------------------------------------------------------------
-- A.3 - Creación de roles (vacíos por ahora, se llenan en A.6)
-- ------------------------------------------------------------
CREATE ROLE ROL_READ_EP1_EQUIPO_JF;
CREATE ROLE ROL_WRITE_EP1_EQUIPO_JF;
CREATE ROLE ROL_AUDIT_EP1_EQUIPO_JF;

-- ============================================================
-- A PARTIR DE AQUÍ: conectar como OWNER_EP1_EQUIPO_JF
-- (usuario/servicio: localhost:1521, Service Name = sys)
-- ============================================================

-- ------------------------------------------------------------
-- A.4 - Creación de tablas, índices y vista
-- ------------------------------------------------------------
CREATE TABLE CLIENTES_EP1_EQUIPO_JF (
    id NUMBER PRIMARY KEY,
    nombre VARCHAR2(100),
    email VARCHAR2(100)
);

CREATE TABLE PEDIDOS_EP1_EQUIPO_JF (
    id NUMBER PRIMARY KEY,
    id_cliente NUMBER REFERENCES CLIENTES_EP1_EQUIPO_JF(id),
    fecha DATE,
    total NUMBER
);

CREATE TABLE PAGOS_EP1_EQUIPO_JF (
    id NUMBER PRIMARY KEY,
    id_pedido NUMBER REFERENCES PEDIDOS_EP1_EQUIPO_JF(id),
    monto NUMBER,
    fecha DATE
);

CREATE INDEX IDX_FECHA_PEDIDO_EP1_EQUIPO_JF ON PEDIDOS_EP1_EQUIPO_JF(fecha);

-- Índice sobre la clave foránea: es la columna usada para cruzar
-- clientes con sus pedidos. Sin índice, esas consultas recorrerían
-- la tabla completa. Con los datos de prueba (3 pedidos) el
-- optimizador no lo necesita; su efecto se medirá con volúmenes
-- mayores en la etapa de optimización.
CREATE INDEX IDX_PEDIDOS_CLIENTE_EP1_EQUIPO_JF ON PEDIDOS_EP1_EQUIPO_JF(id_cliente);

CREATE VIEW VW_RESUMEN_PEDIDOS_EP1_EQUIPO_JF AS
SELECT id_cliente, SUM(total) as total_gastado
FROM PEDIDOS_EP1_EQUIPO_JF
GROUP BY id_cliente;

-- Verificación de índices
SELECT index_name, column_name
FROM user_ind_columns
WHERE table_name = 'PEDIDOS_EP1_EQUIPO_JF'
ORDER BY index_name;

-- ------------------------------------------------------------
-- A.5 - Datos de prueba
-- ------------------------------------------------------------
INSERT INTO CLIENTES_EP1_EQUIPO_JF VALUES (1, 'Ana Torres', 'ana.torres@correo.cl');
INSERT INTO CLIENTES_EP1_EQUIPO_JF VALUES (2, 'Pedro Soto', 'pedro.soto@correo.cl');
INSERT INTO CLIENTES_EP1_EQUIPO_JF VALUES (3, 'Camila Reyes', 'camila.reyes@correo.cl');

INSERT INTO PEDIDOS_EP1_EQUIPO_JF VALUES (100, 1, SYSDATE, 45990);
INSERT INTO PEDIDOS_EP1_EQUIPO_JF VALUES (101, 2, SYSDATE, 12990);
INSERT INTO PEDIDOS_EP1_EQUIPO_JF VALUES (102, 1, SYSDATE, 78990);

INSERT INTO PAGOS_EP1_EQUIPO_JF VALUES (1000, 100, 45990, SYSDATE);
INSERT INTO PAGOS_EP1_EQUIPO_JF VALUES (1001, 101, 12990, SYSDATE);

COMMIT;

-- ------------------------------------------------------------
-- A.6 (parte 1) - Permisos sobre tablas/vista sobre ROL_READ y
-- ROL_WRITE. El dueño de una tabla puede otorgar permisos sobre
-- sus propios objetos sin privilegios especiales.
-- ------------------------------------------------------------
GRANT SELECT ON CLIENTES_EP1_EQUIPO_JF TO ROL_READ_EP1_EQUIPO_JF;
GRANT SELECT ON PEDIDOS_EP1_EQUIPO_JF TO ROL_READ_EP1_EQUIPO_JF;
GRANT SELECT ON PAGOS_EP1_EQUIPO_JF TO ROL_READ_EP1_EQUIPO_JF;
GRANT SELECT ON VW_RESUMEN_PEDIDOS_EP1_EQUIPO_JF TO ROL_READ_EP1_EQUIPO_JF;

-- ROL_WRITE escribe solo en PEDIDOS y PAGOS (no en CLIENTES,
-- que contiene datos personales). Nadie tiene DELETE.
GRANT INSERT, UPDATE ON PEDIDOS_EP1_EQUIPO_JF TO ROL_WRITE_EP1_EQUIPO_JF;
GRANT INSERT, UPDATE ON PAGOS_EP1_EQUIPO_JF TO ROL_WRITE_EP1_EQUIPO_JF;

-- ============================================================
-- VOLVER A conectar como SYS para lo siguiente: asignar un rol
-- a otro rol/usuario requiere ser dueño del rol (SYS los creó).
-- ============================================================

-- ------------------------------------------------------------
-- A.6 (parte 2) - Asignación de roles a usuarios
-- ------------------------------------------------------------
GRANT ROL_READ_EP1_EQUIPO_JF TO ROL_WRITE_EP1_EQUIPO_JF;
GRANT ROL_READ_EP1_EQUIPO_JF TO APP_USER_1_EP1_EQUIPO_JF;
GRANT ROL_WRITE_EP1_EQUIPO_JF TO APP_USER_2_EP1_EQUIPO_JF;

-- ROL_AUDIT: acceso a vistas del diccionario de datos
GRANT SELECT_CATALOG_ROLE TO ROL_AUDIT_EP1_EQUIPO_JF;
GRANT ROL_AUDIT_EP1_EQUIPO_JF TO AUDITOR_EP1_EQUIPO_JF;

-- ------------------------------------------------------------
-- Verificación de permisos efectivos por rol (ejecutar como SYS
-- dentro de la PDB). ROL_AUDIT no aparece porque su acceso viene
-- de SELECT_CATALOG_ROLE (un rol), no de permisos sobre tablas.
-- ------------------------------------------------------------
ALTER SESSION SET CONTAINER = SYS;
SELECT grantee, table_name, privilege
FROM dba_tab_privs
WHERE grantee LIKE 'ROL_%'
ORDER BY grantee, table_name, privilege;
-- Resultado esperado (8 filas):
--   ROL_READ_*  : SELECT sobre CLIENTES, PAGOS, PEDIDOS y VW_RESUMEN_PEDIDOS
--   ROL_WRITE_* : INSERT y UPDATE sobre PAGOS y PEDIDOS

-- ------------------------------------------------------------
-- Verificación general de objetos creados (ejecutar como OWNER)
-- ------------------------------------------------------------
-- SELECT table_name FROM user_tables;
-- SELECT view_name FROM user_views;
-- SELECT index_name FROM user_indexes;
