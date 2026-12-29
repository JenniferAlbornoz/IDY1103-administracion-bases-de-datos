-- ============================================================
-- EP3 · IDY1103 · Equipo JF · Script 01: exportación de las 6 tablas a CSV
-- Oracle 21c · Conexión: OWNER_JF · Ejecutar con F5 · Requiere la carpeta C:\ep3_export
-- Detalle: README_scripts_EP3_EQUIPO_JF.txt
-- ============================================================

-- 1) Fechas en ISO 8601 (año-mes-día T hora:min:seg).
--    Así todas las columnas DATE salen como 2026-11-19T17:41:00
ALTER SESSION SET NLS_DATE_FORMAT = 'YYYY-MM-DD"T"HH24:MI:SS';

-- 2) Decimales con punto y miles con coma.
--    En configuración regional de Chile Oracle podría escribir 12,50
--    y la coma rompería el CSV (la coma separa columnas).
ALTER SESSION SET NLS_NUMERIC_CHARACTERS = '.,';

-- 3) Formato de salida CSV, sin mensajes extra dentro del archivo.
SET SQLFORMAT csv
SET FEEDBACK OFF

-- ------------------------------------------------------------
-- Cada alias de columna lleva el TIPO que tendrá en MongoDB,
-- con la sintaxis de mongoimport --columnsHaveTypes:
--   int32()    número entero
--   string()   texto
--   decimal()  decimal exacto (Decimal128), adecuado para dinero
--   boolean()  verdadero/falso
--   date_go(2006-01-02T15:04:05)  fecha en ISO 8601
--     (2006-01-02T15:04:05 es el "molde" de fecha que usa
--      mongoimport; no es un dato, indica el formato)
-- ------------------------------------------------------------

-- Tabla 1/6: sucursales (20 filas)
SPOOL C:\ep3_export\ep2_stores.csv
SELECT store_id   AS "store_id.int32()",
       store_name AS "store_name.string()",
       region     AS "region.string()"
FROM ep2_stores
ORDER BY store_id;
SPOOL OFF

-- Tabla 2/6: clientes (5.000 filas)
SPOOL C:\ep3_export\ep2_customers.csv
SELECT customer_id AS "customer_id.int32()",
       full_name   AS "full_name.string()",
       email       AS "email.string()",
       created_at  AS "created_at.date_go(2006-01-02T15:04:05)",
       city        AS "city.string()",
       segment     AS "segment.string()"
FROM ep2_customers
ORDER BY customer_id;
SPOOL OFF

-- Tabla 3/6: productos (2.000 filas)
-- is_active es 1/0 en Oracle; se convierte a true/false
SPOOL C:\ep3_export\ep2_products.csv
SELECT product_id   AS "product_id.int32()",
       product_name AS "product_name.string()",
       category     AS "category.string()",
       price        AS "price.decimal()",
       CASE WHEN is_active = 1 THEN 'true' ELSE 'false' END AS "is_active.boolean()"
FROM ep2_products
ORDER BY product_id;
SPOOL OFF

-- Tabla 4/6: pedidos (20.000 filas)
SPOOL C:\ep3_export\ep2_orders.csv
SELECT order_id     AS "order_id.int32()",
       customer_id  AS "customer_id.int32()",
       store_id     AS "store_id.int32()",
       order_ts     AS "order_ts.date_go(2006-01-02T15:04:05)",
       status       AS "status.string()",
       total_amount AS "total_amount.decimal()"
FROM ep2_orders
ORDER BY order_id;
SPOOL OFF

-- Tabla 5/6: detalle de pedidos (100.000 filas; la más lenta)
SPOOL C:\ep3_export\ep2_order_items.csv
SELECT item_id    AS "item_id.int32()",
       order_id   AS "order_id.int32()",
       product_id AS "product_id.int32()",
       qty        AS "qty.int32()",
       unit_price AS "unit_price.decimal()"
FROM ep2_order_items
ORDER BY item_id;
SPOOL OFF

-- Tabla 6/6: pagos (15.000 filas)
SPOOL C:\ep3_export\ep2_payments.csv
SELECT payment_id AS "payment_id.int32()",
       order_id   AS "order_id.int32()",
       paid_ts    AS "paid_ts.date_go(2006-01-02T15:04:05)",
       method     AS "method.string()",
       amount     AS "amount.decimal()"
FROM ep2_payments
ORDER BY payment_id;
SPOOL OFF

-- Volver al formato normal de SQL Developer
SET SQLFORMAT default
SET FEEDBACK ON

-- Marca de tiempo de fin de exportación (para la bitácora)
SELECT 'exportacion_fin: ' || TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD"T"HH24:MI:SS') AS marca FROM dual;
