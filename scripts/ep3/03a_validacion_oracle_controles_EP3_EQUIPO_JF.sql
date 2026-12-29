-- ============================================================
-- EP3 · IDY1103 · Equipo JF · Script 03a: controles de la migración en Oracle (origen)
-- Conexión: OWNER_JF · Ejecutar con F5 · Se compara con el script 03b
-- Detalle: README_scripts_EP3_EQUIPO_JF.txt
-- ============================================================

-- Nivel 1: conteos
SELECT 'stores'      AS tabla, COUNT(*) AS filas FROM ep2_stores
UNION ALL SELECT 'customers',   COUNT(*) FROM ep2_customers
UNION ALL SELECT 'products',    COUNT(*) FROM ep2_products
UNION ALL SELECT 'orders',      COUNT(*) FROM ep2_orders
UNION ALL SELECT 'order_items', COUNT(*) FROM ep2_order_items
UNION ALL SELECT 'payments',    COUNT(*) FROM ep2_payments;

-- Nivel 2: sumas de control
SELECT 'orders.total_amount'        AS control, TO_CHAR(SUM(total_amount), 'FM999999999999990.00') AS valor FROM ep2_orders
UNION ALL SELECT 'order_items.qty*unit_price', TO_CHAR(SUM(qty * unit_price), 'FM999999999999990.00') FROM ep2_order_items
UNION ALL SELECT 'order_items.qty',            TO_CHAR(SUM(qty))                                       FROM ep2_order_items
UNION ALL SELECT 'payments.amount',            TO_CHAR(SUM(amount), 'FM999999999999990.00')       FROM ep2_payments
UNION ALL SELECT 'products.price',             TO_CHAR(SUM(price), 'FM999999999999990.00')        FROM ep2_products
UNION ALL SELECT 'products.activos',           TO_CHAR(SUM(is_active))                                 FROM ep2_products
UNION ALL SELECT 'medido_en', TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD"T"HH24:MI:SS') FROM dual;
