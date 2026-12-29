-- ============================================================
-- EFT · IDY1103 · Equipo JF · Script 06 (v2): respaldo Data Pump de las 6 tablas al bucket
-- Base: SALUD360PROD · Conexión: ADMIN · Ejecutar el archivo completo con F5
-- Detalle: README_scripts_EFT_EQUIPO_JF.txt
-- ============================================================

SET SERVEROUTPUT ON

-- ------------------------------------------------------------
-- Parte 1: valores "antes" en SALUD360PROD
-- ------------------------------------------------------------
SELECT 'EP2_STORES'      AS tabla, COUNT(*) AS filas FROM owner_jf.ep2_stores      UNION ALL
SELECT 'EP2_CUSTOMERS',            COUNT(*)          FROM owner_jf.ep2_customers   UNION ALL
SELECT 'EP2_PRODUCTS',             COUNT(*)          FROM owner_jf.ep2_products    UNION ALL
SELECT 'EP2_ORDERS',               COUNT(*)          FROM owner_jf.ep2_orders      UNION ALL
SELECT 'EP2_ORDER_ITEMS',          COUNT(*)          FROM owner_jf.ep2_order_items UNION ALL
SELECT 'EP2_PAYMENTS',             COUNT(*)          FROM owner_jf.ep2_payments;

SELECT (SELECT SUM(total_amount) FROM owner_jf.ep2_orders)      AS suma_pedidos,
       (SELECT SUM(unit_price)   FROM owner_jf.ep2_order_items) AS suma_items,
       (SELECT SUM(amount)       FROM owner_jf.ep2_payments)    AS suma_pagos
FROM dual;

-- Filas rechazadas por "Carga de datos" (ORA_ERR_NUMBER$ distinto de 0).
-- Resultado esperado: 0 en las 6 (la única fila de cada tabla es de control).
SELECT 'SDW$ERR$_EP2_STORES' AS tabla_errores, COUNT(*) AS filas_rechazadas FROM owner_jf."SDW$ERR$_EP2_STORES"      WHERE ora_err_number$ <> 0 UNION ALL
SELECT 'SDW$ERR$_EP2_CUSTOMERS',   COUNT(*) FROM owner_jf."SDW$ERR$_EP2_CUSTOMERS"   WHERE ora_err_number$ <> 0 UNION ALL
SELECT 'SDW$ERR$_EP2_PRODUCTS',    COUNT(*) FROM owner_jf."SDW$ERR$_EP2_PRODUCTS"    WHERE ora_err_number$ <> 0 UNION ALL
SELECT 'SDW$ERR$_EP2_ORDERS',      COUNT(*) FROM owner_jf."SDW$ERR$_EP2_ORDERS"      WHERE ora_err_number$ <> 0 UNION ALL
SELECT 'SDW$ERR$_EP2_ORDER_ITEMS', COUNT(*) FROM owner_jf."SDW$ERR$_EP2_ORDER_ITEMS" WHERE ora_err_number$ <> 0 UNION ALL
SELECT 'SDW$ERR$_EP2_PAYMENTS',    COUNT(*) FROM owner_jf."SDW$ERR$_EP2_PAYMENTS"    WHERE ora_err_number$ <> 0;

-- ------------------------------------------------------------
-- Parte 2: exportación con Data Pump (modo esquema)
-- ------------------------------------------------------------
DECLARE
  h      NUMBER;
  estado VARCHAR2(30);
  t_ini  TIMESTAMP := SYSTIMESTAMP;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Inicio del respaldo: ' || TO_CHAR(t_ini, 'YYYY-MM-DD HH24:MI:SS TZR'));
  h := DBMS_DATAPUMP.OPEN(operation => 'EXPORT',
                          job_mode  => 'SCHEMA',
                          job_name  => 'EXP_OWNER_JF_EFT');
  DBMS_DATAPUMP.ADD_FILE(h, 'backup_eft_equipoJF_20261215.dmp', 'DATA_PUMP_DIR',
                         filetype  => DBMS_DATAPUMP.KU$_FILE_TYPE_DUMP_FILE,
                         reusefile => 1);
  DBMS_DATAPUMP.ADD_FILE(h, 'backup_eft_equipoJF_20261215.log', 'DATA_PUMP_DIR',
                         filetype  => DBMS_DATAPUMP.KU$_FILE_TYPE_LOG_FILE,
                         reusefile => 1);
  DBMS_DATAPUMP.METADATA_FILTER(h, 'SCHEMA_EXPR', 'IN (''OWNER_JF'')');
  DBMS_DATAPUMP.METADATA_FILTER(h, 'NAME_EXPR',
    'IN (''EP2_STORES'',''EP2_CUSTOMERS'',''EP2_PRODUCTS'',' ||
    '''EP2_ORDERS'',''EP2_ORDER_ITEMS'',''EP2_PAYMENTS'')', 'TABLE');
  DBMS_DATAPUMP.START_JOB(h);
  DBMS_DATAPUMP.WAIT_FOR_JOB(h, estado);
  DBMS_OUTPUT.PUT_LINE('Fin del respaldo:    ' || TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SS TZR'));
  DBMS_OUTPUT.PUT_LINE('Duración:            ' || (SYSTIMESTAMP - t_ini));
  DBMS_OUTPUT.PUT_LINE('Estado del respaldo: ' || estado);
END;
/

-- Archivos generados en DATA_PUMP_DIR
SELECT object_name, bytes, last_modified
FROM   DBMS_CLOUD.LIST_FILES('DATA_PUMP_DIR')
WHERE  object_name LIKE 'backup_eft_equipoJF%'
ORDER  BY object_name;

-- ------------------------------------------------------------
-- Parte 3: contenido del log (filas exportadas por tabla)
-- ------------------------------------------------------------
DECLARE
  f     UTL_FILE.FILE_TYPE;
  linea VARCHAR2(4000);
BEGIN
  f := UTL_FILE.FOPEN('DATA_PUMP_DIR', 'backup_eft_equipoJF_20261215.log', 'r');
  LOOP
    BEGIN
      UTL_FILE.GET_LINE(f, linea);
      DBMS_OUTPUT.PUT_LINE(linea);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN EXIT;
    END;
  END LOOP;
  UTL_FILE.FCLOSE(f);
END;
/

-- ------------------------------------------------------------
-- Parte 4: copia del respaldo al bucket (fuera de la base)
-- ------------------------------------------------------------
BEGIN
  DBMS_CLOUD.PUT_OBJECT(
    credential_name => 'CRED_RESPALDO_EFT',
    object_uri      => 'https://objectstorage.us-phoenix-1.oraclecloud.com/n/axwawztdgr16/b/respaldo-eft-salud360/o/backup_eft_equipoJF_20261215.dmp',
    directory_name  => 'DATA_PUMP_DIR',
    file_name       => 'backup_eft_equipoJF_20261215.dmp');
  DBMS_CLOUD.PUT_OBJECT(
    credential_name => 'CRED_RESPALDO_EFT',
    object_uri      => 'https://objectstorage.us-phoenix-1.oraclecloud.com/n/axwawztdgr16/b/respaldo-eft-salud360/o/backup_eft_equipoJF_20261215.log',
    directory_name  => 'DATA_PUMP_DIR',
    file_name       => 'backup_eft_equipoJF_20261215.log');
  DBMS_OUTPUT.PUT_LINE('Respaldo copiado al bucket respaldo-eft-salud360');
END;
/

-- ------------------------------------------------------------
-- Parte 5: archivos en el bucket (deben aparecer los 2), con tamaño y checksum
-- ------------------------------------------------------------
SELECT object_name, bytes, checksum, last_modified
FROM   DBMS_CLOUD.LIST_OBJECTS(
         credential_name => 'CRED_RESPALDO_EFT',
         location_uri    => 'https://objectstorage.us-phoenix-1.oraclecloud.com/n/axwawztdgr16/b/respaldo-eft-salud360/o/');
