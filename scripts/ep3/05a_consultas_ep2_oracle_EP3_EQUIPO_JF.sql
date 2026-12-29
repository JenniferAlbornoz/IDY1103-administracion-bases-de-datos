-- ============================================================
-- EP3 · IDY1103 · Equipo JF · Script 05a: consultas críticas de la EP2 con fecha de corte fija
-- Oracle 21c · Conexión: OWNER_JF · Ejecutar con F5 · Se compara con el script 05b
-- Detalle: README_scripts_EP3_EQUIPO_JF.txt
-- ============================================================

SET SQLFORMAT default

-- Fechas de corte usadas
SELECT TO_CHAR(MAX(order_ts) - 30, 'YYYY-MM-DD"T"HH24:MI:SS') AS corte_q1_orders FROM ep2_orders;
SELECT TO_CHAR(MAX(paid_ts)  - 30, 'YYYY-MM-DD"T"HH24:MI:SS') AS corte_q3_payments FROM ep2_payments;

-- ------------------------------------------------------------
-- CONSULTA 1 - Top 10 productos por ingresos en los últimos 30
-- días (excluye pedidos cancelados)
-- ------------------------------------------------------------
SELECT p.category, p.product_name,
       TO_CHAR(SUM(oi.qty * oi.unit_price), 'FM999999999990.00') AS ingresos
FROM ep2_order_items oi
JOIN ep2_orders o   ON o.order_id = oi.order_id
JOIN ep2_products p ON p.product_id = oi.product_id
WHERE o.order_ts >= (SELECT MAX(order_ts) - 30 FROM ep2_orders)
  AND o.status <> 'CANCELLED'
GROUP BY p.category, p.product_name
ORDER BY SUM(oi.qty * oi.unit_price) DESC
FETCH FIRST 10 ROWS ONLY;

-- ------------------------------------------------------------
-- CONSULTA 2 - Los 20 clientes mayoristas con mayor monto pagado
-- (versión reescrita de la EP2: LEFT JOIN + GROUP BY)
-- ------------------------------------------------------------
SELECT c.customer_id, c.full_name, c.city,
       COUNT(o.order_id) AS pedidos_pagados,
       TO_CHAR(NVL(SUM(o.total_amount), 0), 'FM999999999990.00') AS monto_pagado
FROM ep2_customers c
LEFT JOIN ep2_orders o ON o.customer_id = c.customer_id AND o.status = 'PAID'
WHERE c.segment = 'Mayorista'
GROUP BY c.customer_id, c.full_name, c.city
ORDER BY NVL(SUM(o.total_amount), 0) DESC
FETCH FIRST 20 ROWS ONLY;

-- ------------------------------------------------------------
-- CONSULTA 3 - Conciliación de cobros de los últimos 30 días por
-- región y medio de pago
-- ------------------------------------------------------------
SELECT s.region, py.method,
       COUNT(*) AS pagos,
       TO_CHAR(SUM(py.amount), 'FM999999999990.00') AS monto_cobrado
FROM ep2_payments py
JOIN ep2_orders o ON o.order_id = py.order_id
JOIN ep2_stores s ON s.store_id = o.store_id
WHERE py.paid_ts >= (SELECT MAX(paid_ts) - 30 FROM ep2_payments)
GROUP BY s.region, py.method
ORDER BY SUM(py.amount) DESC;

SELECT 'medido_en: ' || TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD"T"HH24:MI:SS') AS marca FROM dual;
