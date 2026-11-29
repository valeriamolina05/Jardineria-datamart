/* =====================================================================
   03_Extraccion_Staging.sql
   ETAPA 1 - EXTRACCION: jardineria (origen)  ->  Staging_Jardineria.stg_*
   Estrategia: carga completa (full refresh). Se vacian las tablas stg_*
   y se copian las filas del origen sin transformar. Al final se concilia
   el numero de filas origen vs. destino y se registra en etl_log.
   ===================================================================== */
USE Staging_Jardineria;
GO

-- Vaciado de la zona de aterrizaje y de la bitacora (cada corrida del ETL empieza limpia)
TRUNCATE TABLE dbo.etl_log;
TRUNCATE TABLE dbo.stg_pago;
TRUNCATE TABLE dbo.stg_detalle_pedido;
TRUNCATE TABLE dbo.stg_pedido;
TRUNCATE TABLE dbo.stg_producto;
TRUNCATE TABLE dbo.stg_categoria_producto;
TRUNCATE TABLE dbo.stg_cliente;
TRUNCATE TABLE dbo.stg_empleado;
TRUNCATE TABLE dbo.stg_oficina;
GO

-- Extraccion (consultas SQL sobre la base origen)
INSERT INTO dbo.stg_oficina
       (id_oficina, descripcion, ciudad, pais, region, codigo_postal, telefono, linea_direccion1, linea_direccion2)
SELECT ID_oficina, Descripcion, ciudad, pais, region, codigo_postal, telefono, linea_direccion1, linea_direccion2
FROM   jardineria.dbo.oficina;

INSERT INTO dbo.stg_empleado
       (id_empleado, nombre, apellido1, apellido2, extension, email, id_oficina, id_jefe, puesto)
SELECT ID_empleado, nombre, apellido1, apellido2, extension, email, ID_oficina, ID_jefe, puesto
FROM   jardineria.dbo.empleado;

INSERT INTO dbo.stg_categoria_producto
       (id_categoria, desc_categoria, descripcion_texto)
SELECT Id_Categoria, Desc_Categoria, CAST(descripcion_texto AS VARCHAR(MAX))
FROM   jardineria.dbo.Categoria_producto;

INSERT INTO dbo.stg_cliente
       (id_cliente, nombre_cliente, nombre_contacto, apellido_contacto, telefono, fax, linea_direccion1,
        linea_direccion2, ciudad, region, pais, codigo_postal, id_empleado_rep_ventas, limite_credito)
SELECT ID_cliente, nombre_cliente, nombre_contacto, apellido_contacto, telefono, fax, linea_direccion1,
       linea_direccion2, ciudad, region, pais, codigo_postal, ID_empleado_rep_ventas, limite_credito
FROM   jardineria.dbo.cliente;

INSERT INTO dbo.stg_producto
       (id_producto, codigo_producto, nombre, categoria, dimensiones, proveedor,
        cantidad_en_stock, precio_venta, precio_proveedor)
SELECT ID_producto, CodigoProducto, nombre, Categoria, dimensiones, proveedor,
       cantidad_en_stock, precio_venta, precio_proveedor
FROM   jardineria.dbo.producto;

INSERT INTO dbo.stg_pedido
       (id_pedido, fecha_pedido, fecha_esperada, fecha_entrega, estado, comentarios, id_cliente)
SELECT ID_pedido, fecha_pedido, fecha_esperada, fecha_entrega, estado, CAST(comentarios AS VARCHAR(MAX)), ID_cliente
FROM   jardineria.dbo.pedido;

INSERT INTO dbo.stg_detalle_pedido
       (id_detalle_pedido, id_pedido, id_producto, cantidad, precio_unidad, numero_linea)
SELECT ID_detalle_pedido, ID_pedido, ID_producto, cantidad, precio_unidad, numero_linea
FROM   jardineria.dbo.detalle_pedido;

INSERT INTO dbo.stg_pago
       (id_pago, id_cliente, forma_pago, id_transaccion, fecha_pago, total)
SELECT ID_pago, ID_cliente, forma_pago, id_transaccion, fecha_pago, total
FROM   jardineria.dbo.pago;
GO

-- Conciliacion de filas origen vs. staging
INSERT INTO dbo.etl_log (etapa, tabla, filas_origen, filas_destino, resultado)
SELECT 'EXTRACCION', x.tabla, x.origen, x.destino,
       CASE WHEN x.origen = x.destino THEN 'OK' ELSE 'ERROR' END
FROM (
    SELECT 'oficina' AS tabla,
           (SELECT COUNT(*) FROM jardineria.dbo.oficina) AS origen,
           (SELECT COUNT(*) FROM dbo.stg_oficina) AS destino
    UNION ALL SELECT 'empleado',
           (SELECT COUNT(*) FROM jardineria.dbo.empleado),
           (SELECT COUNT(*) FROM dbo.stg_empleado)
    UNION ALL SELECT 'Categoria_producto',
           (SELECT COUNT(*) FROM jardineria.dbo.Categoria_producto),
           (SELECT COUNT(*) FROM dbo.stg_categoria_producto)
    UNION ALL SELECT 'cliente',
           (SELECT COUNT(*) FROM jardineria.dbo.cliente),
           (SELECT COUNT(*) FROM dbo.stg_cliente)
    UNION ALL SELECT 'producto',
           (SELECT COUNT(*) FROM jardineria.dbo.producto),
           (SELECT COUNT(*) FROM dbo.stg_producto)
    UNION ALL SELECT 'pedido',
           (SELECT COUNT(*) FROM jardineria.dbo.pedido),
           (SELECT COUNT(*) FROM dbo.stg_pedido)
    UNION ALL SELECT 'detalle_pedido',
           (SELECT COUNT(*) FROM jardineria.dbo.detalle_pedido),
           (SELECT COUNT(*) FROM dbo.stg_detalle_pedido)
    UNION ALL SELECT 'pago',
           (SELECT COUNT(*) FROM jardineria.dbo.pago),
           (SELECT COUNT(*) FROM dbo.stg_pago)
) x;
GO

-- Conciliacion de importes: suma de ventas y pagos en origen vs. staging
INSERT INTO dbo.etl_log (etapa, tabla, filas_origen, filas_destino, resultado)
SELECT 'EXTRACCION', 'importe detalle_pedido (suma cantidad*precio)',
       o.v, s.v, CASE WHEN o.v = s.v THEN 'OK' ELSE 'ERROR' END
FROM (SELECT CAST(SUM(cantidad * precio_unidad) AS INT) AS v FROM jardineria.dbo.detalle_pedido) o
CROSS JOIN (SELECT CAST(SUM(cantidad * precio_unidad) AS INT) AS v FROM dbo.stg_detalle_pedido) s
UNION ALL
SELECT 'EXTRACCION', 'importe pago (suma total)',
       o.v, s.v, CASE WHEN o.v = s.v THEN 'OK' ELSE 'ERROR' END
FROM (SELECT CAST(SUM(total) AS INT) AS v FROM jardineria.dbo.pago) o
CROSS JOIN (SELECT CAST(SUM(total) AS INT) AS v FROM dbo.stg_pago) s;
GO

-- Resultado de la conciliacion
SELECT etapa, tabla, filas_origen, filas_destino, resultado
FROM dbo.etl_log
WHERE etapa = 'EXTRACCION'
ORDER BY id_log;
GO

-- Integridad de lo extraido (todos los controles deben dar 0)
SELECT 'stg_detalle_pedido sin pedido' AS control, COUNT(*) AS casos
FROM dbo.stg_detalle_pedido d LEFT JOIN dbo.stg_pedido p ON p.id_pedido = d.id_pedido
WHERE p.id_pedido IS NULL
UNION ALL
SELECT 'stg_detalle_pedido sin producto', COUNT(*)
FROM dbo.stg_detalle_pedido d LEFT JOIN dbo.stg_producto p ON p.id_producto = d.id_producto
WHERE p.id_producto IS NULL
UNION ALL
SELECT 'stg_pedido sin cliente', COUNT(*)
FROM dbo.stg_pedido p LEFT JOIN dbo.stg_cliente c ON c.id_cliente = p.id_cliente
WHERE c.id_cliente IS NULL
UNION ALL
SELECT 'stg_pago sin cliente', COUNT(*)
FROM dbo.stg_pago p LEFT JOIN dbo.stg_cliente c ON c.id_cliente = p.id_cliente
WHERE c.id_cliente IS NULL
UNION ALL
SELECT 'stg_cliente sin representante', COUNT(*)
FROM dbo.stg_cliente c LEFT JOIN dbo.stg_empleado e ON e.id_empleado = c.id_empleado_rep_ventas
WHERE e.id_empleado IS NULL
UNION ALL
SELECT 'stg_producto sin categoria', COUNT(*)
FROM dbo.stg_producto p LEFT JOIN dbo.stg_categoria_producto c ON c.id_categoria = p.categoria
WHERE c.id_categoria IS NULL;
GO
