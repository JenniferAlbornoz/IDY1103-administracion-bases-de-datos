@echo off
REM ============================================================
REM EP3 - IDY1103 - Equipo JF - Script 02: importacion de los 6 CSV a Atlas (capa raw)
REM Ejecutar en CMD - mongoimport pide la contrasena en cada comando
REM Detalle: README_scripts_EP3_EQUIPO_JF.txt
REM ============================================================
REM Parametros usados en cada comando:
REM   --uri               direccion del cluster + base de datos destino
REM   --username          usuario de Atlas (la clave se pide aparte)
REM   --collection        coleccion destino (capa raw = copia fiel 1:1)
REM   --type csv          formato del archivo de entrada
REM   --headerline        la 1a linea del CSV trae los nombres de campo
REM   --columnsHaveTypes  la cabecera trae el tipo: campo.int32(), etc.
REM   --parseGrace stop   si un valor no calza con su tipo, se DETIENE
REM                       (no se importan datos a medias)
REM   --drop              borra la coleccion raw antes de cargar, para
REM                       que el script se pueda repetir sin duplicar
REM   --file              archivo CSV de origen
REM ============================================================

REM authSource=admin: en Atlas los usuarios se autentican contra la BD
REM "admin". Sin este parametro mongoimport busco el usuario en
REM db_ep3_equipo_jf y fallo con "bad auth" (desviacion registrada en
REM la bitacora el 21-11-2026 03:56).
set URI=mongodb+srv://ep3-cluster.pmbfsqv.mongodb.net/db_ep3_equipo_jf?authSource=admin
set USR=jealbornoz_db_user

echo %date% %time%  inicio importacion

mongoimport --uri "%URI%" --username %USR% --collection raw_stores      --type csv --headerline --columnsHaveTypes --parseGrace stop --drop --file C:\ep3_export\ep2_stores.csv
mongoimport --uri "%URI%" --username %USR% --collection raw_customers   --type csv --headerline --columnsHaveTypes --parseGrace stop --drop --file C:\ep3_export\ep2_customers.csv
mongoimport --uri "%URI%" --username %USR% --collection raw_products    --type csv --headerline --columnsHaveTypes --parseGrace stop --drop --file C:\ep3_export\ep2_products.csv
mongoimport --uri "%URI%" --username %USR% --collection raw_orders      --type csv --headerline --columnsHaveTypes --parseGrace stop --drop --file C:\ep3_export\ep2_orders.csv
mongoimport --uri "%URI%" --username %USR% --collection raw_order_items --type csv --headerline --columnsHaveTypes --parseGrace stop --drop --file C:\ep3_export\ep2_order_items.csv
mongoimport --uri "%URI%" --username %USR% --collection raw_payments    --type csv --headerline --columnsHaveTypes --parseGrace stop --drop --file C:\ep3_export\ep2_payments.csv

echo %date% %time%  fin importacion
