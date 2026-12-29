-- ============================================================
-- EFT · IDY1103 · Equipo JF · Script 09: lectura de vistas de rendimiento para OWNER_JF
-- Base: SALUD360PROD · Conexión: ADMIN · Ejecutar con F5
-- Detalle: README_scripts_EFT_EQUIPO_JF.txt
-- ============================================================

GRANT SELECT ON SYS.V_$SESSION                 TO owner_jf;
GRANT SELECT ON SYS.V_$SQL                     TO owner_jf;
GRANT SELECT ON SYS.V_$SQL_PLAN                TO owner_jf;
GRANT SELECT ON SYS.V_$SQL_PLAN_STATISTICS_ALL TO owner_jf;

-- Verificación: deben aparecer las 4 vistas con privilegio SELECT
SELECT grantee, table_name, privilege
FROM   dba_tab_privs
WHERE  grantee = 'OWNER_JF'
ORDER  BY table_name;
