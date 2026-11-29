/* =====================================================================
   06_Carga_DataMart.sql
   ETAPA 3 - CARGA: Staging_Jardineria.trf_*  ->  DM_Jardineria
   Orden: dimensiones primero (generan las claves sustitutas) y despues
   los hechos (resuelven cada clave de negocio a su clave sustituta).
   El script es re-ejecutable (vacia hechos y dimensiones antes de cargar).
   ===================================================================== */
USE DM_Jardineria;
GO

-- Vaciado en orden inverso a las dependencias (las claves sustitutas continuan su numeracion)
DELETE FROM dbo.fact_pagos;
DELETE FROM dbo.fact_ventas;
DELETE FROM dbo.dim_estado_pedido;
DELETE FROM dbo.dim_empleado;
DELETE FROM dbo.dim_producto;
DELETE FROM dbo.dim_cliente;
DELETE FROM dbo.dim_tiempo;
GO

/* ---------- dim_tiempo: calendario 2006-2009 + miembro "sin fecha" ---------- */
INSERT INTO dbo.dim_tiempo
       (sk_tiempo, fecha, anio, trimestre, mes, nombre_mes, anio_mes, dia, dia_semana, nombre_dia, es_fin_semana)
VALUES (-1, NULL, 0, 0, 0, 'Sin fecha', 0, 0, 0, 'Sin fecha', 0);
GO

WITH fechas AS (
    SELECT CAST('2006-01-01' AS DATE) AS fecha
    UNION ALL
    SELECT DATEADD(day, 1, fecha) FROM fechas WHERE fecha < '2009-12-31'
)
INSERT INTO dbo.dim_tiempo
       (sk_tiempo, fecha, anio, trimestre, mes, nombre_mes, anio_mes, dia, dia_semana, nombre_dia, es_fin_semana)
SELECT YEAR(fecha) * 10000 + MONTH(fecha) * 100 + DAY(fecha),
       fecha,
       YEAR(fecha),
       (MONTH(fecha) + 2) / 3,
       MONTH(fecha),
       CASE MONTH(fecha) WHEN 1 THEN 'Enero'   WHEN 2 THEN 'Febrero'    WHEN 3 THEN 'Marzo'
                         WHEN 4 THEN 'Abril'   WHEN 5 THEN 'Mayo'       WHEN 6 THEN 'Junio'
                         WHEN 7 THEN 'Julio'   WHEN 8 THEN 'Agosto'     WHEN 9 THEN 'Septiembre'
                         WHEN 10 THEN 'Octubre' WHEN 11 THEN 'Noviembre' ELSE 'Diciembre' END,
       YEAR(fecha) * 100 + MONTH(fecha),
       DAY(fecha),
       (DATEDIFF(day, '1900-01-01', fecha) % 7) + 1,          -- 1900-01-01 fue lunes
       CASE (DATEDIFF(day, '1900-01-01', fecha) % 7) + 1
            WHEN 1 THEN 'Lunes'   WHEN 2 THEN 'Martes' WHEN 3 THEN 'Miercoles' WHEN 4 THEN 'Jueves'
            WHEN 5 THEN 'Viernes' WHEN 6 THEN 'Sabado' ELSE 'Domingo' END,
       CASE WHEN (DATEDIFF(day, '1900-01-01', fecha) % 7) + 1 >= 6 THEN 1 ELSE 0 END
FROM fechas
OPTION (MAXRECURSION 0);
GO

/* ---------- dim_cliente (solo clientes canonicos: sin duplicados) ---------- */
INSERT INTO dbo.dim_cliente
       (id_cliente_origen, nombre_cliente, nombre_contacto, telefono, direccion, ciudad, region, pais,
        codigo_postal, limite_credito, segmento_credito)
SELECT id_cliente_origen, nombre_cliente, nombre_contacto, telefono, direccion, ciudad, region, pais,
       codigo_postal, limite_credito, segmento_credito
FROM   Staging_Jardineria.dbo.trf_cliente
WHERE  ind_duplicado = 0
ORDER BY id_cliente_origen;

/* ---------- dim_producto ---------- */
INSERT INTO dbo.dim_producto
       (id_producto_origen, codigo_producto, nombre, categoria, proveedor, dimensiones, cantidad_en_stock,
        precio_venta_lista, precio_proveedor, margen_unitario_lista, margen_pct_lista, rango_precio)
SELECT id_producto, codigo_producto, nombre, categoria, proveedor, dimensiones, cantidad_en_stock,
       precio_venta, precio_proveedor, margen_unitario, margen_pct, rango_precio
FROM   Staging_Jardineria.dbo.trf_producto
ORDER BY id_producto;

/* ---------- dim_empleado (con oficina y jefe desnormalizados) ---------- */
INSERT INTO dbo.dim_empleado
       (id_empleado_origen, nombre_completo, puesto, email, extension, nombre_jefe,
        codigo_oficina, ciudad_oficina, pais_oficina, region_oficina)
SELECT id_empleado, nombre_completo, puesto, email, extension, nombre_jefe,
       codigo_oficina, ciudad_oficina, pais_oficina, region_oficina
FROM   Staging_Jardineria.dbo.trf_empleado
ORDER BY id_empleado;

/* ---------- dim_estado_pedido ---------- */
INSERT INTO dbo.dim_estado_pedido (estado, es_venta_efectiva)
SELECT DISTINCT estado, CASE WHEN estado = 'Rechazado' THEN 0 ELSE 1 END
FROM   Staging_Jardineria.dbo.trf_pedido;
GO

/* ---------- fact_ventas (grano: una fila por linea de pedido) ---------- */
INSERT INTO dbo.fact_ventas
       (sk_tiempo_pedido, sk_tiempo_entrega, sk_cliente, sk_producto, sk_empleado, sk_estado_pedido,
        id_pedido, id_detalle_pedido, numero_linea, cantidad, precio_unidad, importe_venta,
        costo_total, margen_bruto, dias_retraso_entrega, ind_fechas_validas, ind_precio_atipico)
SELECT tp.sk_tiempo,
       COALESCE(te.sk_tiempo, -1),
       dc.sk_cliente,
       dp.sk_producto,
       de.sk_empleado,
       es.sk_estado_pedido,
       d.id_pedido, d.id_detalle_pedido, d.numero_linea, d.cantidad, d.precio_unidad, d.importe_venta,
       d.costo_total, d.margen_bruto, o.dias_retraso, o.ind_fechas_validas, d.ind_precio_atipico
FROM   Staging_Jardineria.dbo.trf_detalle d
JOIN   Staging_Jardineria.dbo.trf_pedido  o  ON o.id_pedido = d.id_pedido
JOIN   Staging_Jardineria.dbo.trf_cliente c  ON c.id_cliente_origen = o.id_cliente_canonico
JOIN   dbo.dim_tiempo        tp ON tp.fecha = o.fecha_pedido
LEFT JOIN dbo.dim_tiempo     te ON te.fecha = o.fecha_entrega
JOIN   dbo.dim_cliente       dc ON dc.id_cliente_origen = o.id_cliente_canonico
JOIN   dbo.dim_producto      dp ON dp.id_producto_origen = d.id_producto
JOIN   dbo.dim_empleado      de ON de.id_empleado_origen = c.id_empleado_rep_ventas
JOIN   dbo.dim_estado_pedido es ON es.estado = o.estado
ORDER BY d.id_detalle_pedido;

/* ---------- fact_pagos (grano: una fila por pago) ---------- */
INSERT INTO dbo.fact_pagos
       (sk_tiempo_pago, sk_cliente, id_pago_origen, id_transaccion, forma_pago, total_pago)
SELECT tp.sk_tiempo, dc.sk_cliente, p.id_pago, p.id_transaccion, p.forma_pago, p.total
FROM   Staging_Jardineria.dbo.trf_pago p
JOIN   dbo.dim_tiempo  tp ON tp.fecha = p.fecha_pago
JOIN   dbo.dim_cliente dc ON dc.id_cliente_origen = p.id_cliente_canonico
ORDER BY p.id_pago;
GO

/* ---------- Conciliacion de la carga (se registra en etl_log de staging) ---------- */
INSERT INTO Staging_Jardineria.dbo.etl_log (etapa, tabla, filas_origen, filas_destino, resultado)
SELECT 'CARGA', x.tabla, x.origen, x.destino,
       CASE WHEN x.origen = x.destino THEN 'OK' ELSE 'ERROR' END
FROM (
    SELECT 'dim_cliente' AS tabla,
           (SELECT COUNT(*) FROM Staging_Jardineria.dbo.trf_cliente WHERE ind_duplicado = 0) AS origen,
           (SELECT COUNT(*) FROM dbo.dim_cliente) AS destino
    UNION ALL SELECT 'dim_producto',
           (SELECT COUNT(*) FROM Staging_Jardineria.dbo.trf_producto), (SELECT COUNT(*) FROM dbo.dim_producto)
    UNION ALL SELECT 'dim_empleado',
           (SELECT COUNT(*) FROM Staging_Jardineria.dbo.trf_empleado), (SELECT COUNT(*) FROM dbo.dim_empleado)
    UNION ALL SELECT 'dim_estado_pedido',
           (SELECT COUNT(DISTINCT estado) FROM Staging_Jardineria.dbo.trf_pedido), (SELECT COUNT(*) FROM dbo.dim_estado_pedido)
    UNION ALL SELECT 'dim_tiempo (1461 dias + miembro -1)',
           1462, (SELECT COUNT(*) FROM dbo.dim_tiempo)
    UNION ALL SELECT 'fact_ventas',
           (SELECT COUNT(*) FROM Staging_Jardineria.dbo.trf_detalle), (SELECT COUNT(*) FROM dbo.fact_ventas)
    UNION ALL SELECT 'fact_pagos',
           (SELECT COUNT(*) FROM Staging_Jardineria.dbo.trf_pago), (SELECT COUNT(*) FROM dbo.fact_pagos)
) x;
GO

SELECT etapa, tabla, filas_origen, filas_destino, resultado
FROM Staging_Jardineria.dbo.etl_log
WHERE etapa = 'CARGA'
ORDER BY id_log;
GO
