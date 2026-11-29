/* =====================================================================
   00_Verificacion_Entorno.sql
   Proyecto : ETL Jardineria  (Origen -> Staging -> Data Mart)
   Objetivo : Verificar disponibilidad y consistencia de las bases antes
              de ejecutar el proceso ETL.
   Motor    : SQL Server 2017 o superior
   ===================================================================== */

-- 1) Disponibilidad de las bases de datos del proyecto
SELECT name AS base_datos, create_date, state_desc
FROM sys.databases
WHERE name IN ('jardineria', 'Staging_Jardineria', 'DM_Jardineria');
GO

-- 2) Volumen de la base origen (tablas que alimentan el modelo estrella)
USE jardineria;
GO

SELECT 'oficina' AS tabla, COUNT(*) AS filas FROM dbo.oficina
UNION ALL SELECT 'empleado',           COUNT(*) FROM dbo.empleado
UNION ALL SELECT 'Categoria_producto', COUNT(*) FROM dbo.Categoria_producto
UNION ALL SELECT 'cliente',            COUNT(*) FROM dbo.cliente
UNION ALL SELECT 'producto',           COUNT(*) FROM dbo.producto
UNION ALL SELECT 'pedido',             COUNT(*) FROM dbo.pedido
UNION ALL SELECT 'detalle_pedido',     COUNT(*) FROM dbo.detalle_pedido
UNION ALL SELECT 'pago',               COUNT(*) FROM dbo.pago;
GO

-- 3) Consistencia referencial en el origen (todos los controles deben dar 0)
SELECT 'detalle_pedido sin pedido' AS control, COUNT(*) AS casos
FROM dbo.detalle_pedido d LEFT JOIN dbo.pedido p ON p.ID_pedido = d.ID_pedido
WHERE p.ID_pedido IS NULL
UNION ALL
SELECT 'detalle_pedido sin producto', COUNT(*)
FROM dbo.detalle_pedido d LEFT JOIN dbo.producto p ON p.ID_producto = d.ID_producto
WHERE p.ID_producto IS NULL
UNION ALL
SELECT 'pedido sin cliente', COUNT(*)
FROM dbo.pedido p LEFT JOIN dbo.cliente c ON c.ID_cliente = p.ID_cliente
WHERE c.ID_cliente IS NULL
UNION ALL
SELECT 'pago sin cliente', COUNT(*)
FROM dbo.pago p LEFT JOIN dbo.cliente c ON c.ID_cliente = p.ID_cliente
WHERE c.ID_cliente IS NULL
UNION ALL
SELECT 'cliente sin representante de ventas', COUNT(*)
FROM dbo.cliente c LEFT JOIN dbo.empleado e ON e.ID_empleado = c.ID_empleado_rep_ventas
WHERE e.ID_empleado IS NULL
UNION ALL
SELECT 'producto sin categoria', COUNT(*)
FROM dbo.producto p LEFT JOIN dbo.Categoria_producto c ON c.Id_Categoria = p.Categoria
WHERE c.Id_Categoria IS NULL;
GO
