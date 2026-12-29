-- ============================================================
-- EP2 · IDY1103 · Equipo JF · Script 01: consultas críticas Q1, Q2 y Q3 (línea base ANTES)
-- Conexión: OWNER_JF (OWNER_EP1_EQUIPO_JF)
-- Detalle: README_scripts_EP2_EQUIPO_JF.txt
-- ============================================================

-- ------------------------------------------------------------
-- CONSULTA 1 - Top 10 productos por ingresos en los últimos 30
-- días (excluye pedidos cancelados).
-- Proceso afectado: análisis de ventas y reportes operativos.
-- Une 3 tablas (order_items 100.000 filas, orders, products),
-- filtra por fecha y estado, agrega y ordena.
-- ------------------------------------------------------------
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

-- ------------------------------------------------------------
-- CONSULTA 2 - Los 20 clientes mayoristas con mayor monto pagado.
-- Proceso afectado: seguimiento comercial de clientes clave.
-- Usa dos subconsultas escalares correlacionadas: por cada cliente
-- mayorista se recorre ep2_orders (20.000 filas) dos veces.
-- ------------------------------------------------------------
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


-- ------------------------------------------------------------
-- CONSULTA 3 - Conciliación de cobros de los últimos 30 días por
-- región y medio de pago.
-- Proceso afectado: cierre de caja y conciliación financiera.
-- Une 3 tablas (payments 15.000 filas, orders, stores), filtra por
-- fecha de pago y agrupa. Cubre las tablas no usadas por las
-- consultas 1 y 2 y la clave foránea payments.order_id.
-- ------------------------------------------------------------
SELECT s.region, py.method,
       COUNT(*)       AS pagos,
       SUM(py.amount) AS monto_cobrado
FROM ep2_payments py
JOIN ep2_orders o ON o.order_id = py.order_id
JOIN ep2_stores s ON s.store_id = o.store_id
WHERE py.paid_ts >= SYSDATE - 30
GROUP BY s.region, py.method
ORDER BY monto_cobrado DESC;
