-- ============================================================
-- EFT · IDY1103 · Equipo JF · Script 05: credencial de la base para el bucket de respaldo
-- Bases: SALUD360PROD y SALUD360RESTORE · Conexión: ADMIN
-- Ejecutar el bloque con Ctrl+Enter: usuario y token se escriben en la ventana de variables
-- Detalle: README_scripts_EFT_EQUIPO_JF.txt
-- ============================================================

-- Paso 1: crear la credencial (seleccionar el bloque y ejecutar con Ctrl+Enter)
BEGIN
  DBMS_CLOUD.CREATE_CREDENTIAL(
    credential_name => 'CRED_RESPALDO_EFT',
    username        => :usuario_oci,
    password        => :token_oci);
END;
/

-- Paso 2: comprobar que existe (no muestra el token)
SELECT credential_name, enabled
FROM   user_credentials
WHERE  credential_name = 'CRED_RESPALDO_EFT';

-- Paso 3: probar el acceso al bucket.
-- Si la credencial funciona, la consulta termina SIN error (con 0 filas si el
-- bucket está vacío). Si el token o el usuario están mal: ORA-20401.
SELECT object_name, bytes
FROM   DBMS_CLOUD.LIST_OBJECTS(
         credential_name => 'CRED_RESPALDO_EFT',
         location_uri    => 'https://objectstorage.us-phoenix-1.oraclecloud.com/n/axwawztdgr16/b/respaldo-eft-salud360/o/');
