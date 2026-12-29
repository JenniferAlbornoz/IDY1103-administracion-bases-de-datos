-- ============================================================
-- EP2 · IDY1103 · Equipo JF · Script 02: planes de ejecución y métricas ANTES
-- Conexión: OWNER_JF · Ejecutar con F5, cada bloque 3 veces
-- Detalle: README_scripts_EP2_EQUIPO_JF.txt
-- ============================================================

-- ------------------------------------------------------------
-- CONSULTA 1
-- (A) Plan estimado
-- ------------------------------------------------------------
EXPLAIN PLAN SET STATEMENT_ID = 'Q1_ANTES' FOR
SELECT p.category, p.product_name,
       SUM(oi.qty * oi.unit_price) AS ingresos
FROM ep2_order_items oi
JOIN ep2_orders o   ON o.order_id = oi.order_id
JOIN ep2_products p ON p.product_id = oi.product_id
WHERE o.order_ts >= SYSDATE - 30
  AND o.status <> 'CANCELLED'
GROUP BY p.category, p.product_name
ORDER BY ingresos DESC
FETCH FIRST 10 ROWS ONLY;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'Q1_ANTES', 'TYPICAL'));

-- (B) Ejecución real con métricas (filas reales, tiempo y lecturas
--     lógicas en las columnas A-Rows, A-Time y Buffers)
SELECT /*+ gather_plan_statistics */
       p.category, p.product_name,
       SUM(oi.qty * oi.unit_price) AS ingresos
FROM ep2_order_items oi
JOIN ep2_orders o   ON o.order_id = oi.order_id
JOIN ep2_products p ON p.product_id = oi.product_id
WHERE o.order_ts >= SYSDATE - 30
  AND o.status <> 'CANCELLED'
GROUP BY p.category, p.product_name
ORDER BY ingresos DESC
FETCH FIRST 10 ROWS ONLY;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST'));


-- ------------------------------------------------------------
-- CONSULTA 2
-- (A) Plan estimado
-- ------------------------------------------------------------
EXPLAIN PLAN SET STATEMENT_ID = 'Q2_ANTES' FOR
SELECT c.customer_id, c.full_name, c.city,
       (SELECT COUNT(*)
          FROM ep2_orders o
         WHERE o.customer_id = c.customer_id
           AND o.status = 'PAID') AS pedidos_pagados,
       (SELECT NVL(SUM(o.total_amount), 0)
          FROM ep2_orders o
         WHERE o.customer_id = c.customer_id
           AND o.status = 'PAID') AS monto_pagado
FROM ep2_customers c
WHERE c.segment = 'Mayorista'
ORDER BY monto_pagado DESC
FETCH FIRST 20 ROWS ONLY;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'Q2_ANTES', 'TYPICAL'));

-- (B) Ejecución real con métricas
SELECT /*+ gather_plan_statistics */
       c.customer_id, c.full_name, c.city,
       (SELECT COUNT(*)
          FROM ep2_orders o
         WHERE o.customer_id = c.customer_id
           AND o.status = 'PAID') AS pedidos_pagados,
       (SELECT NVL(SUM(o.total_amount), 0)
          FROM ep2_orders o
         WHERE o.customer_id = c.customer_id
           AND o.status = 'PAID') AS monto_pagado
FROM ep2_customers c
WHERE c.segment = 'Mayorista'
ORDER BY monto_pagado DESC
FETCH FIRST 20 ROWS ONLY;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST'));


-- ------------------------------------------------------------
-- CONSULTA 3
-- (A) Plan estimado
-- ------------------------------------------------------------
EXPLAIN PLAN SET STATEMENT_ID = 'Q3_ANTES' FOR
SELECT s.region, py.method,
       COUNT(*)       AS pagos,
       SUM(py.amount) AS monto_cobrado
FROM ep2_payments py
JOIN ep2_orders o ON o.order_id = py.order_id
JOIN ep2_stores s ON s.store_id = o.store_id
WHERE py.paid_ts >= SYSDATE - 30
GROUP BY s.region, py.method
ORDER BY monto_cobrado DESC;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'Q3_ANTES', 'TYPICAL'));

-- (B) Ejecución real con métricas
SELECT /*+ gather_plan_statistics */
       s.region, py.method,
       COUNT(*)       AS pagos,
       SUM(py.amount) AS monto_cobrado
FROM ep2_payments py
JOIN ep2_orders o ON o.order_id = py.order_id
JOIN ep2_stores s ON s.store_id = o.store_id
WHERE py.paid_ts >= SYSDATE - 30
GROUP BY s.region, py.method
ORDER BY monto_cobrado DESC;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST'));
