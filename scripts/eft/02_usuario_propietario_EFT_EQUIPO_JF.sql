-- ============================================================
-- EFT · IDY1103 · Equipo JF · Script 02: usuario propietario OWNER_JF
-- Base: SALUD360PROD · Conexión: ADMIN · Ejecutar con F5
-- Escribir la contraseña solo al ejecutar; el archivo se guarda con ESCRIBE_AQUI_LA_CONTRASEÑA
-- Detalle: README_scripts_EFT_EQUIPO_JF.txt
-- ============================================================

-- Usuario propietario del esquema del caso (equivalente al OWNER de la EP1)
CREATE USER owner_jf IDENTIFIED BY "ESCRIBE_AQUI_LA_CONTRASEÑA";

-- Solo los privilegios necesarios para crear y administrar sus tablas
GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE TO owner_jf;
ALTER USER owner_jf QUOTA UNLIMITED ON DATA;

-- Permite entrar a Database Actions con este usuario
BEGIN
  ORDS_ADMIN.ENABLE_SCHEMA(
    p_enabled             => TRUE,
    p_schema              => 'OWNER_JF',
    p_url_mapping_type    => 'BASE_PATH',
    p_url_mapping_pattern => 'owner_jf',
    p_auto_rest_auth      => TRUE);
  COMMIT;
END;
/
