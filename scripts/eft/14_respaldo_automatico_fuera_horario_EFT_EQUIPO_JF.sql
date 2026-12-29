-- ============================================================
-- EFT · IDY1103 · Equipo JF · Script 14: respaldo automático diario a las 02:00
-- Base: SALUD360PROD · Conexión: ADMIN · Ejecutar cada parte por separado con F5
-- Detalle: README_scripts_EFT_EQUIPO_JF.txt
-- ============================================================

SET SERVEROUTPUT ON

-- ============================================================
-- PARTE 1 - Tabla de control de respaldos
-- ============================================================
CREATE TABLE respaldo_eft_control (
  id_ejecucion  NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  inicio_chile  TIMESTAMP WITH TIME ZONE NOT NULL,
  fin_chile     TIMESTAMP WITH TIME ZONE,
  archivo_dmp   VARCHAR2(200),
  bytes_dmp     NUMBER,
  estado        VARCHAR2(400)
);


-- ============================================================
-- PARTE 2 - Procedimiento de respaldo
-- ============================================================
-- AUTHID CURRENT_USER: el procedimiento se ejecuta con los privilegios de
-- quien lo llama (ADMIN, también cuando lo llama la tarea programada).
-- Data Pump necesita los roles de exportación de ADMIN, y esos roles no
-- se activan dentro de un procedimiento con los derechos del dueño.
CREATE OR REPLACE PROCEDURE p_respaldo_diario_eft AUTHID CURRENT_USER AS
  c_bucket CONSTANT VARCHAR2(200) :=
    'https://objectstorage.us-phoenix-1.oraclecloud.com/n/axwawztdgr16/b/respaldo-eft-salud360/o/';
  v_ini    TIMESTAMP WITH TIME ZONE := SYSTIMESTAMP AT TIME ZONE 'America/Santiago';
  v_base   VARCHAR2(100) := 'backup_eft_equipoJF_' || TO_CHAR(v_ini, 'YYYYMMDD_HH24MI');
  v_dmp    VARCHAR2(120) := v_base || '.dmp';
  v_log    VARCHAR2(120) := v_base || '.log';
  v_id     NUMBER;
  v_bytes  NUMBER;
  h        NUMBER;
  estado   VARCHAR2(30);
  v_error  VARCHAR2(400);
BEGIN
  -- Registro de inicio
  INSERT INTO respaldo_eft_control (inicio_chile, archivo_dmp, estado)
  VALUES (v_ini, v_dmp, 'EN CURSO')
  RETURNING id_ejecucion INTO v_id;
  COMMIT;

  -- Exportación (mismo alcance que el script 06: solo las 6 tablas del caso)
  h := DBMS_DATAPUMP.OPEN(operation => 'EXPORT', job_mode => 'SCHEMA',
                          job_name  => 'EXP_DIARIO_' || TO_CHAR(v_ini, 'YYYYMMDDHH24MISS'));
  DBMS_DATAPUMP.ADD_FILE(h, v_dmp, 'DATA_PUMP_DIR',
                         filetype => DBMS_DATAPUMP.KU$_FILE_TYPE_DUMP_FILE);
  DBMS_DATAPUMP.ADD_FILE(h, v_log, 'DATA_PUMP_DIR',
                         filetype => DBMS_DATAPUMP.KU$_FILE_TYPE_LOG_FILE);
  DBMS_DATAPUMP.METADATA_FILTER(h, 'SCHEMA_EXPR', 'IN (''OWNER_JF'')');
  DBMS_DATAPUMP.METADATA_FILTER(h, 'NAME_EXPR',
    'IN (''EP2_STORES'',''EP2_CUSTOMERS'',''EP2_PRODUCTS'',' ||
    '''EP2_ORDERS'',''EP2_ORDER_ITEMS'',''EP2_PAYMENTS'')', 'TABLE');
  DBMS_DATAPUMP.START_JOB(h);
  DBMS_DATAPUMP.WAIT_FOR_JOB(h, estado);

  -- Validación: si no terminó bien, no se sube nada y la tarea falla
  IF estado <> 'COMPLETED' THEN
    RAISE_APPLICATION_ERROR(-20001, 'Data Pump terminó en estado ' || estado);
  END IF;

  -- Tamaño del respaldo antes de subirlo
  SELECT bytes INTO v_bytes
  FROM   DBMS_CLOUD.LIST_FILES('DATA_PUMP_DIR')
  WHERE  object_name = v_dmp;

  -- Copia fuera de la base (bucket privado con control de versiones)
  DBMS_CLOUD.PUT_OBJECT('CRED_RESPALDO_EFT', c_bucket || v_dmp, 'DATA_PUMP_DIR', v_dmp);
  DBMS_CLOUD.PUT_OBJECT('CRED_RESPALDO_EFT', c_bucket || v_log, 'DATA_PUMP_DIR', v_log);

  -- Limpieza local (la copia queda en el bucket)
  DBMS_CLOUD.DELETE_FILE('DATA_PUMP_DIR', v_dmp);
  DBMS_CLOUD.DELETE_FILE('DATA_PUMP_DIR', v_log);

  UPDATE respaldo_eft_control
  SET    fin_chile = SYSTIMESTAMP AT TIME ZONE 'America/Santiago',
         bytes_dmp = v_bytes,
         estado    = 'COMPLETADO Y COPIADO AL BUCKET'
  WHERE  id_ejecucion = v_id;
  COMMIT;
EXCEPTION
  WHEN OTHERS THEN
    -- SQLERRM no se puede usar dentro de una sentencia SQL: se guarda antes
    v_error := SUBSTR('ERROR: ' || SQLERRM, 1, 400);
    UPDATE respaldo_eft_control
    SET    fin_chile = SYSTIMESTAMP AT TIME ZONE 'America/Santiago',
           estado    = v_error
    WHERE  id_ejecucion = v_id;
    COMMIT;
    RAISE;  -- la tarea queda registrada como fallida y se reintenta
END;
/

-- Debe quedar VALID
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'P_RESPALDO_DIARIO_EFT';

-- Si quedara INVALID, aquí aparecen TODOS los errores de compilación
-- con su línea (si está VALID, esta consulta no devuelve filas)
SELECT line, position, text
FROM   user_errors
WHERE  name = 'P_RESPALDO_DIARIO_EFT'
ORDER  BY sequence;


-- ============================================================
-- PARTE 3 - Programación diaria a las 02:00 (hora de Chile)
-- ============================================================
BEGIN
  DBMS_SCHEDULER.CREATE_JOB(
    job_name        => 'JOB_RESPALDO_DIARIO_EFT',
    job_type        => 'STORED_PROCEDURE',
    job_action      => 'P_RESPALDO_DIARIO_EFT',
    start_date      => TO_TIMESTAMP_TZ('2026-12-17 02:00:00 America/Santiago',
                                       'YYYY-MM-DD HH24:MI:SS TZR'),
    repeat_interval => 'FREQ=DAILY;BYHOUR=2;BYMINUTE=0;BYSECOND=0',
    enabled         => FALSE,
    comments        => 'Respaldo diario Data Pump de OWNER_JF al bucket, fuera del horario de atención');
  DBMS_SCHEDULER.SET_ATTRIBUTE('JOB_RESPALDO_DIARIO_EFT', 'RESTART_ON_FAILURE', TRUE);
  DBMS_SCHEDULER.SET_ATTRIBUTE('JOB_RESPALDO_DIARIO_EFT', 'LOGGING_LEVEL',
                               DBMS_SCHEDULER.LOGGING_FULL);
  DBMS_SCHEDULER.ENABLE('JOB_RESPALDO_DIARIO_EFT');
END;
/

-- Tarea activa y próxima ejecución (debe ser a las 02:00 -03:00)
SELECT job_name, enabled, state, repeat_interval,
       TO_CHAR(next_run_date, 'DD-MM-YYYY HH24:MI TZR') AS proxima_ejecucion,
       restart_on_failure
FROM   user_scheduler_jobs
WHERE  job_name = 'JOB_RESPALDO_DIARIO_EFT';


-- ============================================================
-- PARTE 4 - Prueba inmediata de la tarea (sin esperar a las 02:00)
-- Se ejecuta la misma tarea una vez ahora. La programación diaria
-- no cambia.
-- ============================================================
BEGIN
  DBMS_SCHEDULER.RUN_JOB('JOB_RESPALDO_DIARIO_EFT', use_current_session => TRUE);
END;
/

-- Resultado registrado por el procedimiento
SELECT id_ejecucion,
       TO_CHAR(inicio_chile, 'DD-MM-YYYY HH24:MI:SS') AS inicio_chile,
       TO_CHAR(fin_chile,    'DD-MM-YYYY HH24:MI:SS') AS fin_chile,
       ROUND((CAST(fin_chile AS DATE) - CAST(inicio_chile AS DATE)) * 86400) AS segundos,
       archivo_dmp, bytes_dmp, estado
FROM   respaldo_eft_control
ORDER  BY id_ejecucion;

-- Archivos en el bucket (deben aparecer el .dmp y el .log nuevos)
SELECT object_name, bytes, checksum, last_modified
FROM   DBMS_CLOUD.LIST_OBJECTS(
         credential_name => 'CRED_RESPALDO_EFT',
         location_uri    => 'https://objectstorage.us-phoenix-1.oraclecloud.com/n/axwawztdgr16/b/respaldo-eft-salud360/o/')
ORDER  BY last_modified;


-- ============================================================
-- PARTE 5 - Seguimiento de las ejecuciones programadas
-- (ejecutar los días siguientes para ver las corridas de las 02:00)
-- ============================================================
SELECT TO_CHAR(actual_start_date AT TIME ZONE 'America/Santiago',
               'DD-MM-YYYY HH24:MI:SS') AS inicio_chile,
       run_duration, status, error#, additional_info
FROM   user_scheduler_job_run_details
WHERE  job_name = 'JOB_RESPALDO_DIARIO_EFT'
ORDER  BY actual_start_date;

SELECT id_ejecucion,
       TO_CHAR(inicio_chile, 'DD-MM-YYYY HH24:MI:SS') AS inicio_chile,
       archivo_dmp, bytes_dmp, estado
FROM   respaldo_eft_control
ORDER  BY id_ejecucion;
