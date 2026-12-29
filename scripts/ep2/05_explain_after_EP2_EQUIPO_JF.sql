-- ============================================================
-- EP2 · IDY1103 · Equipo JF · Script 05: planes de ejecución y métricas DESPUÉS
-- Conexión: OWNER_JF · Un bloque a la vez con F5
-- Detalle: README_scripts_EP2_EQUIPO_JF.txt
-- ============================================================

-- ------------------------------------------------------------
-- BLOQUE Q1
-- ------------------------------------------------------------
EXPLAIN PLAN SET STATEMENT_ID = 'Q1_DESPUES' FOR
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

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'Q1_DESPUES', 'TYPICAL'));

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
-- BLOQUE Q2 (original)
-- ------------------------------------------------------------
EXPLAIN PLAN SET STATEMENT_ID = 'Q2_DESPUES' FOR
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

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'Q2_DESPUES', 'TYPICAL'));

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
-- BLOQUE Q2 (reescrita)
-- ------------------------------------------------------------
EXPLAIN PLAN SET STATEMENT_ID = 'Q2R_DESPUES' FOR
SELECT c.customer_id, c.full_name, c.city,
       COUNT(o.order_id)              AS pedidos_pagados,
       NVL(SUM(o.total_amount), 0)    AS monto_pagado
FROM ep2_customers c
LEFT JOIN ep2_orders o
       ON o.customer_id = c.customer_id
      AND o.status = 'PAID'
WHERE c.segment = 'Mayorista'
GROUP BY c.customer_id, c.full_name, c.city
ORDER BY monto_pagado DESC
FETCH FIRST 20 ROWS ONLY;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'Q2R_DESPUES', 'TYPICAL'));

SELECT /*+ gather_plan_statistics */
       c.customer_id, c.full_name, c.city,
       COUNT(o.order_id)              AS pedidos_pagados,
       NVL(SUM(o.total_amount), 0)    AS monto_pagado
FROM ep2_customers c
LEFT JOIN ep2_orders o
       ON o.customer_id = c.customer_id
      AND o.status = 'PAID'
WHERE c.segment = 'Mayorista'
GROUP BY c.customer_id, c.full_name, c.city
ORDER BY monto_pagado DESC
FETCH FIRST 20 ROWS ONLY;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST'));

-- ------------------------------------------------------------
-- BLOQUE Q3
-- ------------------------------------------------------------
EXPLAIN PLAN SET STATEMENT_ID = 'Q3_DESPUES' FOR
SELECT s.region, py.method,
       COUNT(*)       AS pagos,
       SUM(py.amount) AS monto_cobrado
FROM ep2_payments py
JOIN ep2_orders o ON o.order_id = py.order_id
JOIN ep2_stores s ON s.store_id = o.store_id
WHERE py.paid_ts >= SYSDATE - 30
GROUP BY s.region, py.method
ORDER BY monto_cobrado DESC;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'Q3_DESPUES', 'TYPICAL'));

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
