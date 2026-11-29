/* =====================================================================
   07_Consultas_Analiticas.sql
   Consultas sobre el Data Mart para la toma de decisiones.
   Criterio de "venta": pedidos NO rechazados (es_venta_efectiva = 1).
   Los margenes excluyen lineas con precio atipico (ind_precio_atipico = 1).
   ===================================================================== */
USE DM_Jardineria;
GO

-- Q01. PRODUCTO MAS VENDIDO (por unidades)
SELECT TOP 1 p.codigo_producto, p.nombre AS producto, p.categoria,
       SUM(f.cantidad)                AS unidades_vendidas,
       SUM(f.importe_venta)           AS importe_total,
       COUNT(DISTINCT f.id_pedido)    AS pedidos
FROM dbo.fact_ventas f
JOIN dbo.dim_producto      p ON p.sk_producto = f.sk_producto
JOIN dbo.dim_estado_pedido e ON e.sk_estado_pedido = f.sk_estado_pedido
WHERE e.es_venta_efectiva = 1
GROUP BY p.codigo_producto, p.nombre, p.categoria
ORDER BY unidades_vendidas DESC, importe_total DESC;
GO

-- Q02. TOP 10 de productos mas vendidos (unidades) con su participacion
SELECT TOP 10 p.codigo_producto, p.nombre AS producto, p.categoria,
       SUM(f.cantidad)      AS unidades_vendidas,
       SUM(f.importe_venta) AS importe_total,
       ROUND(100.0 * SUM(f.cantidad) / SUM(SUM(f.cantidad)) OVER (), 2) AS pct_unidades
FROM dbo.fact_ventas f
JOIN dbo.dim_producto      p ON p.sk_producto = f.sk_producto
JOIN dbo.dim_estado_pedido e ON e.sk_estado_pedido = f.sk_estado_pedido
WHERE e.es_venta_efectiva = 1
GROUP BY p.codigo_producto, p.nombre, p.categoria
ORDER BY unidades_vendidas DESC, importe_total DESC;
GO

-- Q03. TOP 10 de productos por importe de ventas
SELECT TOP 10 p.codigo_producto, p.nombre AS producto, p.categoria,
       SUM(f.importe_venta) AS importe_total,
       SUM(f.cantidad)      AS unidades_vendidas
FROM dbo.fact_ventas f
JOIN dbo.dim_producto      p ON p.sk_producto = f.sk_producto
JOIN dbo.dim_estado_pedido e ON e.sk_estado_pedido = f.sk_estado_pedido
WHERE e.es_venta_efectiva = 1
GROUP BY p.codigo_producto, p.nombre, p.categoria
ORDER BY importe_total DESC;
GO

-- Q04. Producto mas vendido DENTRO de cada categoria
SELECT t.categoria, t.producto, t.unidades_vendidas
FROM (
    SELECT p.categoria, p.nombre AS producto, SUM(f.cantidad) AS unidades_vendidas,
           ROW_NUMBER() OVER (PARTITION BY p.categoria ORDER BY SUM(f.cantidad) DESC) AS rk
    FROM dbo.fact_ventas f
    JOIN dbo.dim_producto      p ON p.sk_producto = f.sk_producto
    JOIN dbo.dim_estado_pedido e ON e.sk_estado_pedido = f.sk_estado_pedido
    WHERE e.es_venta_efectiva = 1
    GROUP BY p.categoria, p.nombre
) t
WHERE t.rk = 1
ORDER BY t.unidades_vendidas DESC;
GO

-- Q05. Ventas por categoria (unidades, importe, participacion y margen)
SELECT p.categoria,
       SUM(f.cantidad)      AS unidades,
       SUM(f.importe_venta) AS importe,
       ROUND(100.0 * SUM(f.importe_venta) / SUM(SUM(f.importe_venta)) OVER (), 2) AS pct_importe,
       SUM(CASE WHEN f.ind_precio_atipico = 0 THEN f.margen_bruto ELSE 0 END) AS margen_bruto,
       ROUND(100.0 * SUM(CASE WHEN f.ind_precio_atipico = 0 THEN f.margen_bruto ELSE 0 END)
             / SUM(CASE WHEN f.ind_precio_atipico = 0 THEN f.importe_venta END), 2) AS margen_pct
FROM dbo.fact_ventas f
JOIN dbo.dim_producto      p ON p.sk_producto = f.sk_producto
JOIN dbo.dim_estado_pedido e ON e.sk_estado_pedido = f.sk_estado_pedido
WHERE e.es_venta_efectiva = 1
GROUP BY p.categoria
ORDER BY importe DESC;
GO

-- Q06. Evolucion anual de ventas
SELECT t.anio,
       COUNT(DISTINCT f.id_pedido) AS pedidos,
       SUM(f.cantidad)             AS unidades,
       SUM(f.importe_venta)        AS importe
FROM dbo.fact_ventas f
JOIN dbo.dim_tiempo        t ON t.sk_tiempo = f.sk_tiempo_pedido
JOIN dbo.dim_estado_pedido e ON e.sk_estado_pedido = f.sk_estado_pedido
WHERE e.es_venta_efectiva = 1
GROUP BY t.anio
ORDER BY t.anio;
GO

-- Q07. Estacionalidad: ventas por mes del anio (todos los anios)
SELECT t.mes, t.nombre_mes, SUM(f.importe_venta) AS importe, SUM(f.cantidad) AS unidades
FROM dbo.fact_ventas f
JOIN dbo.dim_tiempo        t ON t.sk_tiempo = f.sk_tiempo_pedido
JOIN dbo.dim_estado_pedido e ON e.sk_estado_pedido = f.sk_estado_pedido
WHERE e.es_venta_efectiva = 1
GROUP BY t.mes, t.nombre_mes
ORDER BY t.mes;
GO

-- Q08. Ventas por pais del cliente
SELECT c.pais,
       COUNT(DISTINCT c.sk_cliente) AS clientes_con_compras,
       SUM(f.cantidad)              AS unidades,
       SUM(f.importe_venta)         AS importe,
       ROUND(100.0 * SUM(f.importe_venta) / SUM(SUM(f.importe_venta)) OVER (), 2) AS pct_importe
FROM dbo.fact_ventas f
JOIN dbo.dim_cliente       c ON c.sk_cliente = f.sk_cliente
JOIN dbo.dim_estado_pedido e ON e.sk_estado_pedido = f.sk_estado_pedido
WHERE e.es_venta_efectiva = 1
GROUP BY c.pais
ORDER BY importe DESC;
GO

-- Q09. Top 10 clientes por importe comprado
SELECT TOP 10 c.nombre_cliente, c.ciudad, c.pais, c.segmento_credito,
       COUNT(DISTINCT f.id_pedido) AS pedidos,
       SUM(f.importe_venta)        AS importe
FROM dbo.fact_ventas f
JOIN dbo.dim_cliente       c ON c.sk_cliente = f.sk_cliente
JOIN dbo.dim_estado_pedido e ON e.sk_estado_pedido = f.sk_estado_pedido
WHERE e.es_venta_efectiva = 1
GROUP BY c.nombre_cliente, c.ciudad, c.pais, c.segmento_credito
ORDER BY importe DESC;
GO

-- Q10. Desempeno por representante de ventas y oficina
SELECT TOP 10 em.nombre_completo AS representante, em.ciudad_oficina AS oficina, em.pais_oficina,
       COUNT(DISTINCT f.sk_cliente) AS clientes,
       COUNT(DISTINCT f.id_pedido)  AS pedidos,
       SUM(f.importe_venta)         AS importe
FROM dbo.fact_ventas f
JOIN dbo.dim_empleado      em ON em.sk_empleado = f.sk_empleado
JOIN dbo.dim_estado_pedido e  ON e.sk_estado_pedido = f.sk_estado_pedido
WHERE e.es_venta_efectiva = 1
GROUP BY em.nombre_completo, em.ciudad_oficina, em.pais_oficina
ORDER BY importe DESC;
GO

-- Q11. Ventas por oficina
SELECT em.ciudad_oficina AS oficina, em.pais_oficina AS pais,
       SUM(f.importe_venta) AS importe,
       ROUND(100.0 * SUM(f.importe_venta) / SUM(SUM(f.importe_venta)) OVER (), 2) AS pct_importe
FROM dbo.fact_ventas f
JOIN dbo.dim_empleado      em ON em.sk_empleado = f.sk_empleado
JOIN dbo.dim_estado_pedido e  ON e.sk_estado_pedido = f.sk_estado_pedido
WHERE e.es_venta_efectiva = 1
GROUP BY em.ciudad_oficina, em.pais_oficina
ORDER BY importe DESC;
GO

-- Q12. Productos con mayor margen bruto (sin lineas de precio atipico)
SELECT TOP 10 p.codigo_producto, p.nombre AS producto, p.categoria,
       SUM(f.cantidad)     AS unidades,
       SUM(f.importe_venta) AS importe,
       SUM(f.margen_bruto) AS margen_bruto
FROM dbo.fact_ventas f
JOIN dbo.dim_producto      p ON p.sk_producto = f.sk_producto
JOIN dbo.dim_estado_pedido e ON e.sk_estado_pedido = f.sk_estado_pedido
WHERE e.es_venta_efectiva = 1 AND f.ind_precio_atipico = 0
GROUP BY p.codigo_producto, p.nombre, p.categoria
ORDER BY margen_bruto DESC;
GO

-- Q13. Cumplimiento de la entrega por anio (pedidos entregados con fechas validas)
SELECT x.anio,
       COUNT(*)                                            AS pedidos_entregados,
       SUM(CASE WHEN x.dias_retraso <= 0 THEN 1 ELSE 0 END) AS a_tiempo,
       ROUND(100.0 * SUM(CASE WHEN x.dias_retraso <= 0 THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_a_tiempo,
       ROUND(AVG(x.dias_retraso * 1.0), 2)                 AS retraso_promedio_dias
FROM (
    SELECT DISTINCT f.id_pedido, t.anio, f.dias_retraso_entrega AS dias_retraso
    FROM dbo.fact_ventas f
    JOIN dbo.dim_tiempo t ON t.sk_tiempo = f.sk_tiempo_pedido
    WHERE f.dias_retraso_entrega IS NOT NULL
) x
GROUP BY x.anio
ORDER BY x.anio;
GO

-- Q14. Pedidos e importe por estado
SELECT e.estado,
       COUNT(DISTINCT f.id_pedido) AS pedidos,
       SUM(f.importe_venta)        AS importe,
       ROUND(100.0 * SUM(f.importe_venta) / SUM(SUM(f.importe_venta)) OVER (), 2) AS pct_importe
FROM dbo.fact_ventas f
JOIN dbo.dim_estado_pedido e ON e.sk_estado_pedido = f.sk_estado_pedido
GROUP BY e.estado
ORDER BY importe DESC;
GO

-- Q15. Pagos recibidos por forma de pago
SELECT p.forma_pago, COUNT(*) AS pagos, SUM(p.total_pago) AS total
FROM dbo.fact_pagos p
GROUP BY p.forma_pago
ORDER BY total DESC;
GO

-- Q16. Cartera: ventas efectivas vs. pagos recibidos por cliente (mayores saldos)
SELECT TOP 10 c.nombre_cliente, c.pais,
       COALESCE(v.importe, 0)           AS ventas,
       COALESCE(pg.pagado, 0)           AS pagado,
       COALESCE(v.importe, 0) - COALESCE(pg.pagado, 0) AS saldo_por_cobrar
FROM dbo.dim_cliente c
LEFT JOIN (SELECT f.sk_cliente, SUM(f.importe_venta) AS importe
           FROM dbo.fact_ventas f
           JOIN dbo.dim_estado_pedido e ON e.sk_estado_pedido = f.sk_estado_pedido
           WHERE e.es_venta_efectiva = 1
           GROUP BY f.sk_cliente) v  ON v.sk_cliente = c.sk_cliente
LEFT JOIN (SELECT sk_cliente, SUM(total_pago) AS pagado
           FROM dbo.fact_pagos GROUP BY sk_cliente) pg ON pg.sk_cliente = c.sk_cliente
ORDER BY saldo_por_cobrar DESC;
GO

-- Q17. Rotacion: productos sin ninguna venta, por categoria, y stock inmovilizado
SELECT p.categoria,
       COUNT(*)                                  AS productos_sin_ventas,
       SUM(p.cantidad_en_stock)                  AS unidades_en_stock,
       SUM(p.cantidad_en_stock * p.precio_proveedor) AS valor_stock_al_costo
FROM dbo.dim_producto p
WHERE NOT EXISTS (SELECT 1 FROM dbo.fact_ventas f
                  JOIN dbo.dim_estado_pedido e ON e.sk_estado_pedido = f.sk_estado_pedido
                  WHERE f.sk_producto = p.sk_producto AND e.es_venta_efectiva = 1)
GROUP BY p.categoria
ORDER BY valor_stock_al_costo DESC;
GO
