-- ============================================================
-- EP2 · IDY1103 · Equipo JF · Script 04: consultas para medir el DESPUÉS
-- Conexión: OWNER_JF · Una consulta a la vez con F9, tres corridas
-- Detalle: README_scripts_EP2_EQUIPO_JF.txt
-- ============================================================

-- CONSULTA 1 (sin cambios en el texto: la mejora está en índices y estadísticas)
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

-- CONSULTA 2 (original, para medir el efecto de los índices)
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

-- CONSULTA 2 (reescrita: un solo recorrido con LEFT JOIN + GROUP BY)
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

-- CONSULTA 3 (sin cambios en el texto)
SELECT s.region, py.method,
       COUNT(*)       AS pagos,
       SUM(py.amount) AS monto_cobrado
FROM ep2_payments py
JOIN ep2_orders o ON o.order_id = py.order_id
JOIN ep2_stores s ON s.store_id = o.store_id
WHERE py.paid_ts >= SYSDATE - 30
GROUP BY s.region, py.method
ORDER BY monto_cobrado DESC;

-- ============================================================
-- VERIFICACIÓN DE EQUIVALENCIA (Consulta 2 original vs reescrita)
-- Se comparan TODOS los clientes mayoristas (sin límite de 20 filas)
-- en ambas direcciones. Resultado esperado: 0 filas en cada una,
-- es decir, la reescritura devuelve exactamente los mismos datos.
-- ============================================================

-- Original MINUS reescrita (esperado: 0 filas)
(SELECT c.customer_id, c.full_name, c.city,
        (SELECT COUNT(*) FROM ep2_orders o
          WHERE o.customer_id = c.customer_id AND o.status = 'PAID') AS pedidos_pagados,
        (SELECT NVL(SUM(o.total_amount), 0) FROM ep2_orders o
          WHERE o.customer_id = c.customer_id AND o.status = 'PAID') AS monto_pagado
   FROM ep2_customers c
  WHERE c.segment = 'Mayorista')
MINUS
(SELECT c.customer_id, c.full_name, c.city,
        COUNT(o.order_id) AS pedidos_pagados,
        NVL(SUM(o.total_amount), 0) AS monto_pagado
   FROM ep2_customers c
   LEFT JOIN ep2_orders o ON o.customer_id = c.customer_id AND o.status = 'PAID'
  WHERE c.segment = 'Mayorista'
  GROUP BY c.customer_id, c.full_name, c.city);

-- Reescrita MINUS original (esperado: 0 filas)
(SELECT c.customer_id, c.full_name, c.city,
        COUNT(o.order_id) AS pedidos_pagados,
        NVL(SUM(o.total_amount), 0) AS monto_pagado
   FROM ep2_customers c
   LEFT JOIN ep2_orders o ON o.customer_id = c.customer_id AND o.status = 'PAID'
  WHERE c.segment = 'Mayorista'
  GROUP BY c.customer_id, c.full_name, c.city)
MINUS
(SELECT c.customer_id, c.full_name, c.city,
        (SELECT COUNT(*) FROM ep2_orders o
          WHERE o.customer_id = c.customer_id AND o.status = 'PAID') AS pedidos_pagados,
        (SELECT NVL(SUM(o.total_amount), 0) FROM ep2_orders o
          WHERE o.customer_id = c.customer_id AND o.status = 'PAID') AS monto_pagado
   FROM ep2_customers c
  WHERE c.segment = 'Mayorista');
