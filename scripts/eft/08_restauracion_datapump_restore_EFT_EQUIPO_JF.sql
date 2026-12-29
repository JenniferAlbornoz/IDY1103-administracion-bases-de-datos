-- ============================================================
-- EFT · IDY1103 · Equipo JF · Script 08: restauración del respaldo en la base alternativa
-- Base: SALUD360RESTORE (revisar que la URL diga salud360restore) · Conexión: ADMIN · Ejecutar con F5
-- Detalle: README_scripts_EFT_EQUIPO_JF.txt
-- ============================================================

SET SERVEROUTPUT ON

-- ------------------------------------------------------------
-- Parte 1: descarga + importación
-- ------------------------------------------------------------
DECLARE
  h       NUMBER;
  estado  VARCHAR2(30);
  t_ini   TIMESTAMP := SYSTIMESTAMP;
  t_desc  TIMESTAMP;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Inicio de la restauración: ' || TO_CHAR(t_ini, 'YYYY-MM-DD HH24:MI:SS TZR'));

  DBMS_CLOUD.GET_OBJECT(
    credential_name => 'CRED_RESPALDO_EFT',
    object_uri      => 'https://objectstorage.us-phoenix-1.oraclecloud.com/n/axwawztdgr16/b/respaldo-eft-salud360/o/backup_eft_equipoJF_20261215.dmp',
    directory_name  => 'DATA_PUMP_DIR',
    file_name       => 'backup_eft_equipoJF_20261215.dmp');
  t_desc := SYSTIMESTAMP;
  DBMS_OUTPUT.PUT_LINE('Descarga del respaldo:     ' || (t_desc - t_ini));

  h := DBMS_DATAPUMP.OPEN(operation => 'IMPORT',
                          job_mode  => 'SCHEMA',
                          job_name  => 'IMP_OWNER_JF_EFT');
  DBMS_DATAPUMP.ADD_FILE(h, 'backup_eft_equipoJF_20261215.dmp', 'DATA_PUMP_DIR',
                         filetype => DBMS_DATAPUMP.KU$_FILE_TYPE_DUMP_FILE);
  DBMS_DATAPUMP.ADD_FILE(h, 'restore_eft_equipoJF_20261215.log', 'DATA_PUMP_DIR',
                         filetype  => DBMS_DATAPUMP.KU$_FILE_TYPE_LOG_FILE,
                         reusefile => 1);
  DBMS_DATAPUMP.METADATA_FILTER(h, 'SCHEMA_EXPR', 'IN (''OWNER_JF'')');
  DBMS_DATAPUMP.START_JOB(h);
  DBMS_DATAPUMP.WAIT_FOR_JOB(h, estado);

  DBMS_OUTPUT.PUT_LINE('Importación Data Pump:     ' || (SYSTIMESTAMP - t_desc));
  DBMS_OUTPUT.PUT_LINE('Fin de la restauración:    ' || TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SS TZR'));
  DBMS_OUTPUT.PUT_LINE('Duración total:            ' || (SYSTIMESTAMP - t_ini));
  DBMS_OUTPUT.PUT_LINE('Estado de la restauración: ' || estado);
END;
/

-- ------------------------------------------------------------
-- Parte 2: integridad del archivo descargado (MD5)
-- Checksum del respaldo en el bucket (script 06, ejecución 2):
--   ac8f2f4ca709f442efc7c65626545bd5
-- ------------------------------------------------------------
DECLARE
  f    BFILE := BFILENAME('DATA_PUMP_DIR', 'backup_eft_equipoJF_20261215.dmp');
  b    BLOB;
  md5  VARCHAR2(32);
BEGIN
  DBMS_LOB.CREATETEMPORARY(b, TRUE);
  DBMS_LOB.FILEOPEN(f, DBMS_LOB.FILE_READONLY);
  DBMS_LOB.LOADFROMFILE(b, f, DBMS_LOB.GETLENGTH(f));
  DBMS_LOB.FILECLOSE(f);
  md5 := LOWER(RAWTOHEX(DBMS_CRYPTO.HASH(b, DBMS_CRYPTO.HASH_MD5)));
  DBMS_LOB.FREETEMPORARY(b);
  DBMS_OUTPUT.PUT_LINE('MD5 del .dmp descargado: ' || md5);
  DBMS_OUTPUT.PUT_LINE('MD5 en el bucket:        ac8f2f4ca709f442efc7c65626545bd5');
  DBMS_OUTPUT.PUT_LINE(CASE WHEN md5 = 'ac8f2f4ca709f442efc7c65626545bd5'
                            THEN 'Integridad del archivo: OK (coinciden)'
                            ELSE 'Integridad del archivo: NO coinciden' END);
END;
/

SELECT object_name, bytes, last_modified
FROM   DBMS_CLOUD.LIST_FILES('DATA_PUMP_DIR')
WHERE  object_name LIKE '%eft_equipoJF%'
ORDER  BY object_name;

-- ------------------------------------------------------------
-- Parte 3: log de la importación
-- ------------------------------------------------------------
DECLARE
  f     UTL_FILE.FILE_TYPE;
  linea VARCHAR2(4000);
BEGIN
  f := UTL_FILE.FOPEN('DATA_PUMP_DIR', 'restore_eft_equipoJF_20261215.log', 'r');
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
-- Parte 4: destino después de restaurar (esperado: 1 y 6)
-- ------------------------------------------------------------
SELECT SYS_CONTEXT('USERENV','DB_NAME') AS base_de_datos,
       (SELECT COUNT(*) FROM dba_users  WHERE username = 'OWNER_JF') AS existe_owner_jf,
       (SELECT COUNT(*) FROM dba_tables WHERE owner = 'OWNER_JF')    AS tablas_owner_jf
FROM dual;
