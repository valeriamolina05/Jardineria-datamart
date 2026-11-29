-- ============================================================
-- VALIDACION DE LA CARGA STAGING (ejecutar despues del script 02)
-- ============================================================
USE Staging;
GO
-- 1. Reconciliacion de conteos: origen = cargado + rechazado
SELECT 'oficina' tabla,(SELECT COUNT(*) FROM jardineria.dbo.oficina) origen,(SELECT COUNT(*) FROM stg_oficina) cargados,0 rechazados UNION ALL
SELECT 'empleado',(SELECT COUNT(*) FROM jardineria.dbo.empleado),(SELECT COUNT(*) FROM stg_empleado),0 UNION ALL
SELECT 'categoria',(SELECT COUNT(*) FROM jardineria.dbo.Categoria_producto),(SELECT COUNT(*) FROM stg_categoria),0 UNION ALL
SELECT 'cliente',(SELECT COUNT(*) FROM jardineria.dbo.cliente),(SELECT COUNT(*) FROM stg_cliente),(SELECT COUNT(*) FROM stg_rechazados WHERE tabla_origen='cliente') UNION ALL
SELECT 'producto',(SELECT COUNT(*) FROM jardineria.dbo.producto),(SELECT COUNT(*) FROM stg_producto),0 UNION ALL
SELECT 'pedido',(SELECT COUNT(*) FROM jardineria.dbo.pedido),(SELECT COUNT(*) FROM stg_pedido),(SELECT COUNT(*) FROM stg_rechazados WHERE tabla_origen='pedido') UNION ALL
SELECT 'detalle_pedido',(SELECT COUNT(*) FROM jardineria.dbo.detalle_pedido),(SELECT COUNT(*) FROM stg_detalle_pedido),(SELECT COUNT(*) FROM stg_rechazados WHERE tabla_origen='detalle_pedido') UNION ALL
SELECT 'pago',(SELECT COUNT(*) FROM jardineria.dbo.pago),(SELECT COUNT(*) FROM stg_pago),(SELECT COUNT(*) FROM stg_rechazados WHERE tabla_origen='pago');
GO
-- 2. Integridad referencial en Staging (todos deben ser 0)
SELECT
 (SELECT COUNT(*) FROM stg_pedido WHERE id_cliente NOT IN (SELECT id_cliente FROM stg_cliente)) AS pedido_sin_cliente,
 (SELECT COUNT(*) FROM stg_detalle_pedido WHERE id_pedido NOT IN (SELECT id_pedido FROM stg_pedido)) AS detalle_sin_pedido,
 (SELECT COUNT(*) FROM stg_detalle_pedido WHERE id_producto NOT IN (SELECT id_producto FROM stg_producto)) AS detalle_sin_producto,
 (SELECT COUNT(*) FROM stg_pago WHERE id_cliente NOT IN (SELECT id_cliente FROM stg_cliente)) AS pago_sin_cliente,
 (SELECT COUNT(*) FROM stg_producto WHERE id_categoria NOT IN (SELECT id_categoria FROM stg_categoria)) AS producto_sin_categoria,
 (SELECT COUNT(*) FROM stg_empleado WHERE id_oficina NOT IN (SELECT id_oficina FROM stg_oficina)) AS empleado_sin_oficina;
GO
-- 3. Totales monetarios (origen vs Staging, solo registros validos)
SELECT (SELECT SUM(d.cantidad*d.precio_unidad) FROM jardineria.dbo.detalle_pedido d
        JOIN jardineria.dbo.pedido p ON p.ID_pedido=d.ID_pedido
        WHERE p.ID_cliente IN (SELECT ID_cliente FROM jardineria.dbo.cliente)) AS ventas_origen,
       (SELECT SUM(total_linea) FROM stg_detalle_pedido) AS ventas_staging,
       (SELECT SUM(total) FROM jardineria.dbo.pago WHERE ID_cliente IN (SELECT ID_cliente FROM jardineria.dbo.cliente)) AS pagos_origen,
       (SELECT SUM(total) FROM stg_pago) AS pagos_staging;
GO
-- 4. Registros rechazados y alertas de calidad
SELECT tabla_origen, motivo, COUNT(*) AS registros FROM stg_rechazados GROUP BY tabla_origen, motivo ORDER BY tabla_origen;
SELECT alerta_calidad, COUNT(*) AS pedidos FROM stg_pedido GROUP BY alerta_calidad;
GO
