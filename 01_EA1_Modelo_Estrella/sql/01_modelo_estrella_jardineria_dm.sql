/* =====================================================================
   EA1 - Modelo estrella del data mart de ventas (SQL Server / T-SQL)
   Fuente: Anexo A del informe EA1_ModeloEstrella_ValeriaMolina.pdf
   (transcrito tal cual; solo se reunieron las lineas que el PDF partia).

   Data mart de ventas - Base de datos Jardineria
   Modelo estrella: fact_ventas + dim_tiempo, dim_producto,
                    dim_cliente, dim_empleado
   Grano de la tabla de hechos: una linea de pedido (detalle_pedido)

   Requisito: la base 'jardineria' debe existir en la misma instancia
   (ver 03_EA3_ETL_DataMart/scripts/01_Origen_CreacionJardineria.sql).
   ===================================================================== */

DROP DATABASE IF EXISTS jardineria_dm;
GO
CREATE DATABASE jardineria_dm;
GO
USE jardineria_dm;
GO


CREATE TABLE dim_tiempo (
  id_tiempo  INT      NOT NULL,   -- clave inteligente AAAAMMDD
  fecha      DATE     NOT NULL,
  anio       SMALLINT NOT NULL,
  semestre   TINYINT  NOT NULL,
  trimestre  TINYINT  NOT NULL,
  mes        TINYINT  NOT NULL,
  nombre_mes VARCHAR(15) NOT NULL,
  dia        TINYINT  NOT NULL,
  dia_semana VARCHAR(10) NOT NULL,
  CONSTRAINT pk_dim_tiempo PRIMARY KEY (id_tiempo)
);

CREATE TABLE dim_producto (
  id_producto         INT IDENTITY(1,1) NOT NULL,  -- clave subrogada
  id_producto_origen  INT          NOT NULL,       -- producto.ID_producto
  codigo_producto     VARCHAR(15)  NOT NULL,
  nombre_producto     VARCHAR(70)  NOT NULL,
  id_categoria_origen INT          NOT NULL,       -- Categoria_producto.Id_Categoria
  nombre_categoria    VARCHAR(50)  NOT NULL,
  descripcion_categoria VARCHAR(255) NULL,
  dimensiones         VARCHAR(25)  NULL,
  proveedor           VARCHAR(50)  NULL,
  precio_venta        DECIMAL(15,2) NOT NULL,
  precio_proveedor    DECIMAL(15,2) NULL,
  CONSTRAINT pk_dim_producto PRIMARY KEY (id_producto),
  CONSTRAINT uq_dim_producto_origen UNIQUE (id_producto_origen)
);

CREATE TABLE dim_cliente (
  id_cliente        INT IDENTITY(1,1) NOT NULL,
  id_cliente_origen INT          NOT NULL,         -- cliente.ID_cliente
  nombre_cliente    VARCHAR(50)  NOT NULL,
  nombre_contacto   VARCHAR(30)  NULL,
  apellido_contacto VARCHAR(30)  NULL,
  ciudad            VARCHAR(50)  NOT NULL,
  region            VARCHAR(50)  NULL,
  pais              VARCHAR(50)  NULL,
  codigo_postal     VARCHAR(10)  NULL,
  limite_credito    DECIMAL(15,2) NULL,
  CONSTRAINT pk_dim_cliente PRIMARY KEY (id_cliente),
  CONSTRAINT uq_dim_cliente_origen UNIQUE (id_cliente_origen)
);

CREATE TABLE dim_empleado (
  id_empleado        INT IDENTITY(1,1) NOT NULL,
  id_empleado_origen INT          NOT NULL,        -- empleado.ID_empleado
  nombre_completo    VARCHAR(152) NOT NULL,
  puesto             VARCHAR(50)  NULL,
  codigo_oficina     VARCHAR(10)  NOT NULL,        -- oficina.Descripcion
  ciudad_oficina     VARCHAR(30)  NOT NULL,
  pais_oficina       VARCHAR(50)  NOT NULL,
  CONSTRAINT pk_dim_empleado PRIMARY KEY (id_empleado),
  CONSTRAINT uq_dim_empleado_origen UNIQUE (id_empleado_origen)
);

CREATE TABLE fact_ventas (
  id_venta          BIGINT IDENTITY(1,1) NOT NULL,
  id_tiempo         INT      NOT NULL,
  id_producto       INT      NOT NULL,
  id_cliente        INT      NOT NULL,
  id_empleado       INT      NOT NULL,
  id_pedido         INT      NOT NULL,   -- dimension degenerada
  id_detalle_pedido INT      NOT NULL,   -- trazabilidad con detalle_pedido
  numero_linea      SMALLINT NOT NULL,
  estado_pedido     VARCHAR(15) NOT NULL, -- Entregado / Pendiente / Rechazado
  cantidad          INT      NOT NULL,
  precio_unidad     DECIMAL(15,2) NOT NULL,
  total_venta       DECIMAL(15,2) NOT NULL, -- cantidad * precio_unidad
  CONSTRAINT pk_fact_ventas PRIMARY KEY (id_venta),
  CONSTRAINT uq_fact_ventas_detalle UNIQUE (id_detalle_pedido),
  CONSTRAINT fk_fv_tiempo   FOREIGN KEY (id_tiempo)   REFERENCES dim_tiempo (id_tiempo),
  CONSTRAINT fk_fv_producto FOREIGN KEY (id_producto) REFERENCES dim_producto (id_producto),
  CONSTRAINT fk_fv_cliente  FOREIGN KEY (id_cliente)  REFERENCES dim_cliente (id_cliente),
  CONSTRAINT fk_fv_empleado FOREIGN KEY (id_empleado) REFERENCES dim_empleado (id_empleado),
  CONSTRAINT ck_fv_cantidad CHECK (cantidad > 0)
);
GO

SET LANGUAGE Spanish;   -- nombres de mes y dia en espanol

-- Calendario completo entre la primera y la ultima fecha de pedido
DECLARE @ini DATE = (SELECT MIN(fecha_pedido) FROM jardineria.dbo.pedido);
DECLARE @fin DATE = (SELECT MAX(fecha_pedido) FROM jardineria.dbo.pedido);
WHILE @ini <= @fin
BEGIN
  INSERT INTO dim_tiempo
  VALUES (CONVERT(INT, FORMAT(@ini, 'yyyyMMdd')), @ini, YEAR(@ini),
          CASE WHEN MONTH(@ini) <= 6 THEN 1 ELSE 2 END,
          DATEPART(QUARTER, @ini), MONTH(@ini), DATENAME(MONTH, @ini),
          DAY(@ini), DATENAME(WEEKDAY, @ini));
  SET @ini = DATEADD(DAY, 1, @ini);
END;

INSERT INTO dim_producto (id_producto_origen, codigo_producto, nombre_producto,
       id_categoria_origen, nombre_categoria, descripcion_categoria,
       dimensiones, proveedor, precio_venta, precio_proveedor)
SELECT p.ID_producto, p.CodigoProducto, p.nombre,
       c.Id_Categoria, c.Desc_Categoria, CAST(c.descripcion_texto AS VARCHAR(255)),
       p.dimensiones, p.proveedor, p.precio_venta, p.precio_proveedor
FROM jardineria.dbo.producto p
JOIN jardineria.dbo.Categoria_producto c ON c.Id_Categoria = p.Categoria;

INSERT INTO dim_cliente (id_cliente_origen, nombre_cliente, nombre_contacto,
       apellido_contacto, ciudad, region, pais, codigo_postal, limite_credito)
SELECT ID_cliente, nombre_cliente, nombre_contacto, apellido_contacto,
       ciudad, region, pais, codigo_postal, limite_credito
FROM jardineria.dbo.cliente;

INSERT INTO dim_empleado (id_empleado_origen, nombre_completo, puesto,
       codigo_oficina, ciudad_oficina, pais_oficina)
SELECT e.ID_empleado,
       CONCAT_WS(' ', e.nombre, e.apellido1, NULLIF(e.apellido2, '')),
       e.puesto, o.Descripcion, o.ciudad, o.pais
FROM jardineria.dbo.empleado e
JOIN jardineria.dbo.oficina o ON o.ID_oficina = e.ID_oficina;

INSERT INTO fact_ventas (id_tiempo, id_producto, id_cliente, id_empleado,
       id_pedido, id_detalle_pedido, numero_linea, estado_pedido, cantidad,
       precio_unidad, total_venta)
SELECT CONVERT(INT, FORMAT(pe.fecha_pedido, 'yyyyMMdd')),
       dp.id_producto, dc.id_cliente, de.id_empleado,
       pe.ID_pedido, d.ID_detalle_pedido, d.numero_linea, pe.estado,
       d.cantidad, d.precio_unidad, d.cantidad * d.precio_unidad
FROM jardineria.dbo.detalle_pedido d
JOIN jardineria.dbo.pedido pe  ON pe.ID_pedido = d.ID_pedido
JOIN jardineria.dbo.cliente cl ON cl.ID_cliente = pe.ID_cliente
JOIN dim_producto dp ON dp.id_producto_origen = d.ID_producto
JOIN dim_cliente  dc ON dc.id_cliente_origen  = pe.ID_cliente
JOIN dim_empleado de ON de.id_empleado_origen = cl.ID_empleado_rep_ventas;
GO

-- 1. Producto mas vendido (unidades)
SELECT TOP 1 p.codigo_producto, p.nombre_producto,
       SUM(f.cantidad) AS unidades_vendidas, SUM(f.total_venta) AS importe
FROM fact_ventas f
JOIN dim_producto p ON p.id_producto = f.id_producto
GROUP BY p.codigo_producto, p.nombre_producto
ORDER BY unidades_vendidas DESC;

-- 2. Categoria con mas productos
SELECT TOP 1 nombre_categoria, COUNT(*) AS cantidad_productos
FROM dim_producto
GROUP BY nombre_categoria
ORDER BY cantidad_productos DESC;

-- 3. Año con mas ventas (importe)
SELECT TOP 1 t.anio, SUM(f.total_venta) AS importe,
       SUM(f.cantidad) AS unidades, COUNT(DISTINCT f.id_pedido) AS pedidos
FROM fact_ventas f
JOIN dim_tiempo t ON t.id_tiempo = f.id_tiempo
GROUP BY t.anio
ORDER BY importe DESC;
