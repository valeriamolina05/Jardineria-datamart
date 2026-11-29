-- ============================================================
-- BASE DE DATOS STAGING: creacion de estructura y carga (ETL)
-- Origen: jardineria (debe existir en la misma instancia)
-- ============================================================
USE master;
GO
IF DB_ID('Staging') IS NOT NULL
BEGIN
  ALTER DATABASE Staging SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
  DROP DATABASE Staging;
END
GO
CREATE DATABASE Staging;
GO
USE Staging;
GO
-- ============================================================
-- STAGING JARDINERIA - ESTRUCTURA
-- ============================================================
CREATE TABLE stg_rechazados (
  id_rechazo INT IDENTITY(1,1) PRIMARY KEY,
  tabla_origen VARCHAR(40) NOT NULL,
  clave_origen VARCHAR(80) NOT NULL,
  motivo VARCHAR(200) NOT NULL,
  fecha_carga DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE stg_oficina (
  id_oficina INT NOT NULL PRIMARY KEY,
  codigo_oficina VARCHAR(10) NOT NULL,
  ciudad VARCHAR(30) NOT NULL,
  pais VARCHAR(50) NOT NULL,
  region VARCHAR(50) NULL,
  codigo_postal VARCHAR(10) NOT NULL,
  fecha_carga DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE stg_empleado (
  id_empleado INT NOT NULL PRIMARY KEY,
  nombre_completo VARCHAR(160) NOT NULL,
  id_oficina INT NOT NULL,
  id_jefe INT NULL,
  puesto VARCHAR(50) NULL,
  fecha_carga DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE stg_categoria (
  id_categoria INT NOT NULL PRIMARY KEY,
  desc_categoria VARCHAR(50) NOT NULL,
  fecha_carga DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE stg_cliente (
  id_cliente INT NOT NULL PRIMARY KEY,
  nombre_cliente VARCHAR(50) NOT NULL,
  ciudad VARCHAR(50) NOT NULL,
  region VARCHAR(50) NULL,
  pais VARCHAR(50) NULL,
  id_empleado_rep_ventas INT NULL,
  limite_credito NUMERIC(15,2) NULL,
  fecha_carga DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE stg_producto (
  id_producto VARCHAR(15) NOT NULL PRIMARY KEY,
  nombre VARCHAR(70) NOT NULL,
  id_categoria INT NOT NULL,
  proveedor VARCHAR(50) NULL,
  cantidad_en_stock SMALLINT NOT NULL,
  precio_venta NUMERIC(15,2) NOT NULL,
  precio_proveedor NUMERIC(15,2) NULL,
  margen_unitario NUMERIC(15,2) NULL,
  fecha_carga DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE stg_pedido (
  id_pedido INT NOT NULL PRIMARY KEY,
  id_cliente INT NOT NULL,
  fecha_pedido DATE NOT NULL,
  fecha_esperada DATE NOT NULL,
  fecha_entrega DATE NULL,
  estado VARCHAR(15) NOT NULL,
  alerta_calidad VARCHAR(100) NULL,
  fecha_carga DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE stg_detalle_pedido (
  id_pedido INT NOT NULL,
  id_producto VARCHAR(15) NOT NULL,
  cantidad INT NOT NULL,
  precio_unidad NUMERIC(15,2) NOT NULL,
  numero_linea SMALLINT NOT NULL,
  total_linea NUMERIC(17,2) NOT NULL,
  fecha_carga DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id_pedido, id_producto)
);
CREATE TABLE stg_pago (
  id_cliente INT NOT NULL,
  id_transaccion VARCHAR(50) NOT NULL,
  forma_pago VARCHAR(40) NOT NULL,
  fecha_pago DATE NOT NULL,
  total NUMERIC(15,2) NOT NULL,
  fecha_carga DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id_cliente, id_transaccion)
);
GO
-- ============================================================
-- CARGA (ETL) DESDE JARDINERIA
-- ============================================================
INSERT INTO stg_oficina (id_oficina,codigo_oficina,ciudad,pais,region,codigo_postal)
SELECT ID_oficina, Descripcion, ciudad, pais, region, codigo_postal FROM jardineria.dbo.oficina;

INSERT INTO stg_empleado (id_empleado,nombre_completo,id_oficina,id_jefe,puesto)
SELECT ID_empleado,
  LTRIM(RTRIM(nombre + ' ' + apellido1 + ' ' + COALESCE(apellido2,''))),
  ID_oficina, ID_jefe, puesto FROM jardineria.dbo.empleado;

INSERT INTO stg_categoria (id_categoria,desc_categoria)
SELECT Id_Categoria, Desc_Categoria FROM jardineria.dbo.Categoria_producto;

-- Clientes: se descartan duplicados exactos (se conserva el menor ID)
INSERT INTO stg_rechazados (tabla_origen,clave_origen,motivo)
SELECT 'cliente', CAST(c.ID_cliente AS VARCHAR(20)), 'Cliente duplicado (mismo nombre y contacto); se conserva el ID menor'
FROM jardineria.dbo.cliente c
WHERE EXISTS (SELECT 1 FROM jardineria.dbo.cliente d WHERE d.nombre_cliente=c.nombre_cliente
              AND d.telefono=c.telefono AND d.ID_cliente < c.ID_cliente);

INSERT INTO stg_cliente (id_cliente,nombre_cliente,ciudad,region,pais,id_empleado_rep_ventas,limite_credito)
SELECT c.ID_cliente, c.nombre_cliente, c.ciudad, c.region, c.pais, c.ID_empleado_rep_ventas, c.limite_credito
FROM jardineria.dbo.cliente c
WHERE NOT EXISTS (SELECT 1 FROM jardineria.dbo.cliente d WHERE d.nombre_cliente=c.nombre_cliente
                  AND d.telefono=c.telefono AND d.ID_cliente < c.ID_cliente);

-- Productos: se depuran espacios y se calcula el margen unitario
INSERT INTO stg_producto (id_producto,nombre,id_categoria,proveedor,cantidad_en_stock,precio_venta,precio_proveedor,margen_unitario)
SELECT LTRIM(RTRIM(ID_producto)),
  LTRIM(RTRIM(nombre)), Categoria, proveedor, cantidad_en_stock, precio_venta, precio_proveedor,
  CASE WHEN precio_proveedor IS NULL THEN NULL ELSE precio_venta - precio_proveedor END
FROM jardineria.dbo.producto;

-- Pedidos: se rechazan los de clientes inexistentes; se marcan alertas de calidad
INSERT INTO stg_rechazados (tabla_origen,clave_origen,motivo)
SELECT 'pedido', CAST(p.ID_pedido AS VARCHAR(20)), 'Cliente ' + CAST(p.ID_cliente AS VARCHAR(20)) + ' no existe en la tabla cliente'
FROM jardineria.dbo.pedido p WHERE NOT EXISTS (SELECT 1 FROM jardineria.dbo.cliente c WHERE c.ID_cliente=p.ID_cliente);

INSERT INTO stg_pedido (id_pedido,id_cliente,fecha_pedido,fecha_esperada,fecha_entrega,estado,alerta_calidad)
SELECT p.ID_pedido, p.ID_cliente, p.fecha_pedido, p.fecha_esperada, p.fecha_entrega, p.estado,
  CASE
    WHEN p.fecha_entrega IS NOT NULL AND p.fecha_entrega < p.fecha_pedido THEN 'Entrega anterior al pedido'
    WHEN p.fecha_esperada < p.fecha_pedido THEN 'Fecha esperada anterior al pedido'
    WHEN p.estado='Entregado' AND p.fecha_entrega IS NULL THEN 'Entregado sin fecha de entrega'
    WHEN p.estado='Pendiente' AND p.fecha_entrega IS NOT NULL THEN 'Pendiente con fecha de entrega'
    WHEN p.estado='Rechazado' AND p.fecha_entrega IS NOT NULL THEN 'Rechazado con fecha de entrega'
    ELSE NULL END
FROM jardineria.dbo.pedido p WHERE EXISTS (SELECT 1 FROM jardineria.dbo.cliente c WHERE c.ID_cliente=p.ID_cliente);

-- Detalle: se rechazan registros huerfanos (pedido inexistente o excluido)
INSERT INTO stg_rechazados (tabla_origen,clave_origen,motivo)
SELECT 'detalle_pedido', CAST(d.ID_pedido AS VARCHAR(20)) + '/' + d.ID_producto,
  CASE WHEN NOT EXISTS (SELECT 1 FROM jardineria.dbo.pedido p WHERE p.ID_pedido=d.ID_pedido)
       THEN 'Pedido no existe en la tabla pedido'
       ELSE 'Pedido excluido por cliente inexistente' END
FROM jardineria.dbo.detalle_pedido d WHERE NOT EXISTS (SELECT 1 FROM stg_pedido p WHERE p.id_pedido=d.ID_pedido);

INSERT INTO stg_detalle_pedido (id_pedido,id_producto,cantidad,precio_unidad,numero_linea,total_linea)
SELECT d.ID_pedido,
  LTRIM(RTRIM(d.ID_producto)),
  d.cantidad, d.precio_unidad, d.numero_linea, d.cantidad * d.precio_unidad
FROM jardineria.dbo.detalle_pedido d WHERE EXISTS (SELECT 1 FROM stg_pedido p WHERE p.id_pedido=d.ID_pedido);

-- Pagos
INSERT INTO stg_rechazados (tabla_origen,clave_origen,motivo)
SELECT 'pago', CAST(g.ID_cliente AS VARCHAR(20)) + '/' + g.id_transaccion, 'Cliente ' + CAST(g.ID_cliente AS VARCHAR(20)) + ' no existe en la tabla cliente'
FROM jardineria.dbo.pago g WHERE NOT EXISTS (SELECT 1 FROM stg_cliente c WHERE c.id_cliente=g.ID_cliente);

INSERT INTO stg_pago (id_cliente,id_transaccion,forma_pago,fecha_pago,total)
SELECT g.ID_cliente,g.id_transaccion,g.forma_pago,g.fecha_pago,g.total
FROM jardineria.dbo.pago g WHERE EXISTS (SELECT 1 FROM stg_cliente c WHERE c.id_cliente=g.ID_cliente);

GO
