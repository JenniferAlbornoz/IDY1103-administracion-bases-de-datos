-- ============================================================
-- EFT · IDY1103 · Equipo JF · Script 07: validación ANTES (PROD) y DESPUÉS (RESTORE)
-- Bases: SALUD360PROD y SALUD360RESTORE · Conexión: ADMIN · Ejecutar con F5 en cada base
-- Detalle: README_scripts_EFT_EQUIPO_JF.txt
-- ============================================================

-- 1) Base en la que se ejecuta y momento de la validación
SELECT SYS_CONTEXT('USERENV', 'DB_NAME')                    AS base_de_datos,
       TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SS TZR')   AS momento
FROM dual;

-- 2) Conteo de filas por tabla del caso (total esperado: 142.020)
SELECT 'EP2_STORES'      AS tabla, COUNT(*) AS filas FROM owner_jf.ep2_stores      UNION ALL
SELECT 'EP2_CUSTOMERS',            COUNT(*)          FROM owner_jf.ep2_customers   UNION ALL
SELECT 'EP2_PRODUCTS',             COUNT(*)          FROM owner_jf.ep2_products    UNION ALL
SELECT 'EP2_ORDERS',               COUNT(*)          FROM owner_jf.ep2_orders      UNION ALL
SELECT 'EP2_ORDER_ITEMS',          COUNT(*)          FROM owner_jf.ep2_order_items UNION ALL
SELECT 'EP2_PAYMENTS',             COUNT(*)          FROM owner_jf.ep2_payments    UNION ALL
SELECT 'TOTAL', (SELECT COUNT(*) FROM owner_jf.ep2_stores) + (SELECT COUNT(*) FROM owner_jf.ep2_customers)
              + (SELECT COUNT(*) FROM owner_jf.ep2_products) + (SELECT COUNT(*) FROM owner_jf.ep2_orders)
              + (SELECT COUNT(*) FROM owner_jf.ep2_order_items) + (SELECT COUNT(*) FROM owner_jf.ep2_payments)
FROM dual;

-- 3) Registros de control: sumas de montos
SELECT (SELECT SUM(total_amount) FROM owner_jf.ep2_orders)      AS suma_pedidos,
       (SELECT SUM(unit_price)   FROM owner_jf.ep2_order_items) AS suma_items,
       (SELECT SUM(amount)       FROM owner_jf.ep2_payments)    AS suma_pagos
FROM dual;

-- 4) Muestra de registros: los 5 primeros pedidos con su cliente y tienda
SELECT o.order_id, o.customer_id, c.full_name, o.store_id, s.store_name,
       TO_CHAR(o.order_ts, 'YYYY-MM-DD HH24:MI:SS') AS order_ts,
       o.status, o.total_amount
FROM   owner_jf.ep2_orders o
JOIN   owner_jf.ep2_customers c ON c.customer_id = o.customer_id
JOIN   owner_jf.ep2_stores    s ON s.store_id    = o.store_id
ORDER  BY o.order_id
FETCH FIRST 5 ROWS ONLY;

-- 5) Objetos esenciales: claves primarias y foráneas del esquema
SELECT constraint_type, COUNT(*) AS cantidad, MIN(status) AS estado
FROM   dba_constraints
WHERE  owner = 'OWNER_JF'
AND    table_name LIKE 'EP2\_%' ESCAPE '\'
AND    constraint_type IN ('P', 'R')
GROUP  BY constraint_type
ORDER  BY constraint_type;
