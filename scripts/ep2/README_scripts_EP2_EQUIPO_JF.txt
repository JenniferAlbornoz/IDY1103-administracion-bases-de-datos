SCRIPTS EP2 - IDY1103 - Equipo JF
=================================

Copia sin cambios de los scripts entregados en la EP2 (22-10-2026).
Motor: Oracle Database 21c local (PDB SYS), esquema OWNER_EP1_EQUIPO_JF.
Ese entorno no se usa en el EFT; los datos se trasladan a Oracle 26ai en
OCI desde los CSV de la EP3 (ver scripts\eft y datos_csv).

Orden de ejecución
------------------
00_instalacion_dataset_oracle_EP2_EQUIPO_JF.sql
    Parte 1 (SYS): lectura de las vistas de rendimiento (V$SQL, V$SQL_PLAN...)
    para OWNER, sin rol DBA. Parte 2 (OWNER): crea y carga las 6 tablas ep2_*
    (20 sucursales, 5.000 clientes, 2.000 productos, 20.000 pedidos,
    100.000 ítems y 15.000 pagos; 142.020 filas en total).
    Ojo: los datos se generan con DBMS_RANDOM, así que ejecutarlo de nuevo
    produce datos distintos. Por eso el EFT no vuelve a ejecutar este script:
    carga los CSV exportados en la EP3, que tienen exactamente los datos
    usados en la EP2.
01_consultas_before_EP2_EQUIPO_JF.sql   Q1, Q2 y Q3 antes de optimizar.
02_explain_before_EP2_EQUIPO_JF.sql     Planes de ejecución ANTES.
03_optimizaciones_EP2_EQUIPO_JF.sql     Estadísticas, índices y reescritura,
                                        un paso a la vez, midiendo cada uno.
04_consultas_after_EP2_EQUIPO_JF.sql    Q1, Q2 y Q3 después de optimizar.
05_explain_after_EP2_EQUIPO_JF.sql      Planes de ejecución DESPUÉS.

Consultas: Q1 ingresos por producto; Q2 clientes mayoristas con mayor monto
pagado; Q3 conciliación de cobros por región y medio de pago.

Resultados principales (lecturas lógicas, antes -> después)
-----------------------------------------------------------
Q1: 534 -> 432    (-19 %)
Q2: 2.299 -> 158  (-93 %)
Q3: 187 -> 77     (-59 %)
Costo medido: con los índices, una carga de 100.000 filas fue 5,5 veces
más lenta (los índices aceleran la lectura y encarecen la escritura).

Carpeta correcciones_ep1
------------------------
Versiones corregidas de los scripts 01 a 03 de la EP1, entregadas con la EP2:
  01  índice sobre la clave foránea de PEDIDOS y verificación de permisos
      por rol.
  02  pruebas adicionales de APP_USER_2 (escritura denegada sobre CLIENTES)
      y prueba de login fallido.
  03  auditoría ampliada (AUDIT SESSION con logins exitosos y fallidos,
      verificación dentro de la PDB) y cifrado de red corregido.
Los scripts 01 y 02 conservan las credenciales de laboratorio de la pauta
de la EP1 (ver scripts\ep1\README_scripts_EP1_EQUIPO_JF.txt).

=====================================================================
 DETALLE DE CADA SCRIPT
 (explicaciones que antes estaban en el encabezado de cada archivo)
=====================================================================

00_instalacion_dataset_oracle_EP2_EQUIPO_JF.sql
  Qué hace: Instalación del dataset (sección Oracle).

01_consultas_before_EP2_EQUIPO_JF.sql
  Qué hace: Consultas críticas Q1, Q2 y Q3 (línea base ANTES).
  Conexión: OWNER_JF (usuario OWNER_EP1_EQUIPO_JF)

02_explain_before_EP2_EQUIPO_JF.sql
  Qué hace: Planes de ejecución y métricas ANTES.
  Conexión: OWNER_JF. Usar "Ejecutar script" (F5).
  Se ejecuta cada bloque 3 veces y se promedia el tiempo.

03_optimizaciones_EP2_EQUIPO_JF.sql
  Qué hace: Optimizaciones, un paso a la vez.
  Conexión: OWNER_JF. Ejecutar cada PASO con "Ejecutar script" (F5).
  Después de cada PASO, medir con el bloque indicado del script 05.
  El ANTES ya está medido: no se repite.

04_consultas_after_EP2_EQUIPO_JF.sql
  Qué hace: Consultas para medir el DESPUÉS.
  Conexión: OWNER_JF. Seleccionar UNA consulta y presionar F9 tres veces.
  La primera corrida es la "fría". Anotar los tres tiempos.

05_explain_after_EP2_EQUIPO_JF.sql
  Qué hace: Planes de ejecución y métricas DESPUÉS.
  Conexión: OWNER_JF. Ejecutar UN bloque a la vez con F5, en una hoja con
    SET PAGESIZE 200 LINESIZE 200
  Leer en el plan real: A-Rows, A-Time y Buffers (lecturas).

01_oracle_creacion_usuarios_roles_objetos_EP1_EQUIPO_JF.sql  (carpeta correcciones_ep1)
  Qué hace: Esquema, usuarios, roles, objetos y datos.
  Ítem A) Base de datos relacional - Oracle
  (versión actualizada: índice sobre la clave foránea y
   verificación de permisos por rol)

02_oracle_pruebas_acceso_EP1_EQUIPO_JF.sql  (carpeta correcciones_ep1)
  Qué hace: Pruebas de acceso permitido y denegado.
  Ítem A) Base de datos relacional - Oracle
  (versión actualizada: pruebas adicionales de APP_USER_2 y
   login fallido)

  Cómo ejecutar: cada bloque requiere una conexión distinta en
  SQL Developer (una conexión por usuario), ya que Oracle no
  permite cambiar de usuario dentro de la misma sesión como sí
  ocurre en MongoDB con db.auth().
  Todas las conexiones usan: localhost:1521, Service Name = sys

03_oracle_seguridad_EP1_EQUIPO_JF.sql  (carpeta correcciones_ep1)
  Qué hace: Políticas de seguridad en Oracle.
  Ítem C) Políticas de seguridad y buenas prácticas - Oracle
  (versión actualizada: auditoría ampliada y cifrado corregido)
