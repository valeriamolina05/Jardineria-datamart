/* =====================================================================
   08_Validaciones.sql
   Controles finales de calidad del ETL. Todos deben devolver 'OK'.
   ===================================================================== */
USE DM_Jardineria;
GO

SELECT v.control, v.esperado, v.obtenido,
       CASE WHEN v.esperado = v.obtenido THEN 'OK' ELSE 'ERROR' END AS resultado
FROM (
    -- 1. Conciliacion de filas
    SELECT 'Filas fact_ventas = lineas de pedido sin duplicados' AS control,
           (SELECT COUNT(*) FROM jardineria.dbo.detalle_pedido)
             - (SELECT COUNT(*) FROM Staging_Jardineria.dbo.dq_incidencias WHERE regla = 'DQ02') AS esperado,
           (SELECT COUNT(*) FROM dbo.fact_ventas) AS obtenido
    UNION ALL SELECT 'Filas fact_pagos = pagos del origen',
           (SELECT COUNT(*) FROM jardineria.dbo.pago), (SELECT COUNT(*) FROM dbo.fact_pagos)
    UNION ALL SELECT 'Filas dim_cliente = clientes sin duplicados',
           (SELECT COUNT(*) FROM jardineria.dbo.cliente)
             - (SELECT COUNT(*) FROM Staging_Jardineria.dbo.dq_incidencias WHERE regla = 'DQ01'),
           (SELECT COUNT(*) FROM dbo.dim_cliente)
    UNION ALL SELECT 'Filas dim_producto = productos del origen',
           (SELECT COUNT(*) FROM jardineria.dbo.producto), (SELECT COUNT(*) FROM dbo.dim_producto)
    UNION ALL SELECT 'Filas dim_empleado = empleados del origen',
           (SELECT COUNT(*) FROM jardineria.dbo.empleado), (SELECT COUNT(*) FROM dbo.dim_empleado)
    UNION ALL SELECT 'Pedidos distintos en fact_ventas = pedidos con detalle en origen',
           (SELECT COUNT(DISTINCT ID_pedido) FROM jardineria.dbo.detalle_pedido),
           (SELECT COUNT(DISTINCT id_pedido) FROM dbo.fact_ventas)

    -- 2. Conciliacion de importes (origen vs. data mart)
    UNION ALL SELECT 'Importe ventas = origen menos duplicados eliminados',
           (SELECT CAST(ROUND(SUM(cantidad * precio_unidad), 2) AS DECIMAL(15,2)) FROM jardineria.dbo.detalle_pedido)
             - COALESCE((SELECT CAST(ROUND(SUM(s.cantidad * s.precio_unidad), 2) AS DECIMAL(15,2))
                         FROM Staging_Jardineria.dbo.stg_detalle_pedido s
                         WHERE NOT EXISTS (SELECT 1 FROM Staging_Jardineria.dbo.trf_detalle t
                                           WHERE t.id_detalle_pedido = s.id_detalle_pedido)), 0),
           (SELECT CAST(ROUND(SUM(importe_venta), 2) AS DECIMAL(15,2)) FROM dbo.fact_ventas)
    UNION ALL SELECT 'Importe pagos = origen',
           (SELECT CAST(ROUND(SUM(total), 2) AS DECIMAL(15,2)) FROM jardineria.dbo.pago),
           (SELECT CAST(ROUND(SUM(total_pago), 2) AS DECIMAL(15,2)) FROM dbo.fact_pagos)
    UNION ALL SELECT 'Unidades vendidas = origen menos duplicados',
           (SELECT SUM(cantidad) FROM jardineria.dbo.detalle_pedido)
             - COALESCE((SELECT SUM(s.cantidad) FROM Staging_Jardineria.dbo.stg_detalle_pedido s
                         WHERE NOT EXISTS (SELECT 1 FROM Staging_Jardineria.dbo.trf_detalle t
                                           WHERE t.id_detalle_pedido = s.id_detalle_pedido)), 0),
           (SELECT SUM(cantidad) FROM dbo.fact_ventas)

    -- 3. Integridad referencial (hechos sin dimension)
    UNION ALL SELECT 'fact_ventas sin dim_cliente', 0,
           (SELECT COUNT(*) FROM dbo.fact_ventas f LEFT JOIN dbo.dim_cliente d ON d.sk_cliente = f.sk_cliente WHERE d.sk_cliente IS NULL)
    UNION ALL SELECT 'fact_ventas sin dim_producto', 0,
           (SELECT COUNT(*) FROM dbo.fact_ventas f LEFT JOIN dbo.dim_producto d ON d.sk_producto = f.sk_producto WHERE d.sk_producto IS NULL)
    UNION ALL SELECT 'fact_ventas sin dim_empleado', 0,
           (SELECT COUNT(*) FROM dbo.fact_ventas f LEFT JOIN dbo.dim_empleado d ON d.sk_empleado = f.sk_empleado WHERE d.sk_empleado IS NULL)
    UNION ALL SELECT 'fact_ventas sin dim_tiempo (pedido o entrega)', 0,
           (SELECT COUNT(*) FROM dbo.fact_ventas f
            LEFT JOIN dbo.dim_tiempo a ON a.sk_tiempo = f.sk_tiempo_pedido
            LEFT JOIN dbo.dim_tiempo b ON b.sk_tiempo = f.sk_tiempo_entrega
            WHERE a.sk_tiempo IS NULL OR b.sk_tiempo IS NULL)
    UNION ALL SELECT 'fact_pagos sin dimension', 0,
           (SELECT COUNT(*) FROM dbo.fact_pagos f
            LEFT JOIN dbo.dim_cliente c ON c.sk_cliente = f.sk_cliente
            LEFT JOIN dbo.dim_tiempo  t ON t.sk_tiempo  = f.sk_tiempo_pago
            WHERE c.sk_cliente IS NULL OR t.sk_tiempo IS NULL)

    -- 4. Reglas de negocio sobre las medidas
    UNION ALL SELECT 'importe_venta <> cantidad * precio_unidad', 0,
           (SELECT COUNT(*) FROM dbo.fact_ventas WHERE ROUND(importe_venta - cantidad * precio_unidad, 2) <> 0)
    UNION ALL SELECT 'margen_bruto <> importe - costo', 0,
           (SELECT COUNT(*) FROM dbo.fact_ventas WHERE ROUND(margen_bruto - (importe_venta - costo_total), 2) <> 0)
    UNION ALL SELECT 'Cantidad o precio no positivos', 0,
           (SELECT COUNT(*) FROM dbo.fact_ventas WHERE cantidad <= 0 OR precio_unidad <= 0)
    UNION ALL SELECT 'Entrega anterior al pedido', 0,
           (SELECT COUNT(*) FROM dbo.fact_ventas f
            JOIN dbo.dim_tiempo a ON a.sk_tiempo = f.sk_tiempo_pedido
            JOIN dbo.dim_tiempo b ON b.sk_tiempo = f.sk_tiempo_entrega
            WHERE f.sk_tiempo_entrega <> -1 AND b.fecha < a.fecha)
    UNION ALL SELECT 'Retraso calculado con fechas invalidas', 0,
           (SELECT COUNT(*) FROM dbo.fact_ventas WHERE ind_fechas_validas = 0 AND dias_retraso_entrega IS NOT NULL)
    UNION ALL SELECT 'Entrega informada en pedido no entregado', 0,
           (SELECT COUNT(*) FROM dbo.fact_ventas f JOIN dbo.dim_estado_pedido e ON e.sk_estado_pedido = f.sk_estado_pedido
            WHERE e.estado <> 'Entregado' AND f.sk_tiempo_entrega <> -1)

    -- 5. Calidad de dimensiones
    UNION ALL SELECT 'Clientes duplicados en dim_cliente (nombre + telefono + ciudad)', 0,
           (SELECT COUNT(*) FROM (SELECT UPPER(nombre_cliente) n, telefono t, UPPER(ciudad) c
                                  FROM dbo.dim_cliente GROUP BY UPPER(nombre_cliente), telefono, UPPER(ciudad)
                                  HAVING COUNT(*) > 1) d)
    UNION ALL SELECT 'Paises no estandarizados en dim_cliente', 0,
           (SELECT COUNT(*) FROM dbo.dim_cliente WHERE pais IN ('Spain', 'USA', 'France', 'United Kingdom', 'EEUU', 'Inglaterra'))
    UNION ALL SELECT 'Atributos nulos o vacios en dim_producto (nombre, categoria, proveedor)', 0,
           (SELECT COUNT(*) FROM dbo.dim_producto
            WHERE nombre IS NULL OR LTRIM(RTRIM(nombre)) = '' OR categoria IS NULL OR proveedor IS NULL OR LTRIM(RTRIM(proveedor)) = '')

    -- 6. Bitacora del ETL
    UNION ALL SELECT 'Etapas del etl_log con resultado ERROR', 0,
           (SELECT COUNT(*) FROM Staging_Jardineria.dbo.etl_log WHERE resultado = 'ERROR')
) v
ORDER BY CASE WHEN v.esperado = v.obtenido THEN 1 ELSE 0 END, v.control;
GO
