/* =====================================================================
   02_Crear_Staging.sql
   Crea (si no existe) la base Staging_Jardineria y sus tablas:
     - stg_*  : copia fiel de las tablas origen (zona de aterrizaje)
     - etl_log / dq_incidencias : trazabilidad y calidad de datos
   El script es re-ejecutable: recrea las tablas, no la base de datos.
   ===================================================================== */
IF DB_ID('Staging_Jardineria') IS NULL
    CREATE DATABASE Staging_Jardineria;
GO

USE Staging_Jardineria;
GO

DROP TABLE IF EXISTS dbo.stg_pago;
DROP TABLE IF EXISTS dbo.stg_detalle_pedido;
DROP TABLE IF EXISTS dbo.stg_pedido;
DROP TABLE IF EXISTS dbo.stg_producto;
DROP TABLE IF EXISTS dbo.stg_categoria_producto;
DROP TABLE IF EXISTS dbo.stg_cliente;
DROP TABLE IF EXISTS dbo.stg_empleado;
DROP TABLE IF EXISTS dbo.stg_oficina;
DROP TABLE IF EXISTS dbo.etl_log;
DROP TABLE IF EXISTS dbo.dq_incidencias;
GO

CREATE TABLE dbo.stg_oficina (
    id_oficina       INT          NOT NULL,
    descripcion      VARCHAR(10)  NULL,
    ciudad           VARCHAR(30)  NULL,
    pais             VARCHAR(50)  NULL,
    region           VARCHAR(50)  NULL,
    codigo_postal    VARCHAR(10)  NULL,
    telefono         VARCHAR(20)  NULL,
    linea_direccion1 VARCHAR(50)  NULL,
    linea_direccion2 VARCHAR(50)  NULL,
    fecha_carga      DATETIME     NOT NULL DEFAULT (GETDATE())
);

CREATE TABLE dbo.stg_empleado (
    id_empleado INT          NOT NULL,
    nombre      VARCHAR(50)  NULL,
    apellido1   VARCHAR(50)  NULL,
    apellido2   VARCHAR(50)  NULL,
    extension   VARCHAR(10)  NULL,
    email       VARCHAR(100) NULL,
    id_oficina  INT          NULL,
    id_jefe     INT          NULL,
    puesto      VARCHAR(50)  NULL,
    fecha_carga DATETIME     NOT NULL DEFAULT (GETDATE())
);

CREATE TABLE dbo.stg_categoria_producto (
    id_categoria     INT          NOT NULL,
    desc_categoria   VARCHAR(50)  NULL,
    descripcion_texto VARCHAR(MAX) NULL,
    fecha_carga      DATETIME     NOT NULL DEFAULT (GETDATE())
);

CREATE TABLE dbo.stg_cliente (
    id_cliente             INT           NOT NULL,
    nombre_cliente         VARCHAR(50)   NULL,
    nombre_contacto        VARCHAR(30)   NULL,
    apellido_contacto      VARCHAR(30)   NULL,
    telefono               VARCHAR(15)   NULL,
    fax                    VARCHAR(15)   NULL,
    linea_direccion1       VARCHAR(50)   NULL,
    linea_direccion2       VARCHAR(50)   NULL,
    ciudad                 VARCHAR(50)   NULL,
    region                 VARCHAR(50)   NULL,
    pais                   VARCHAR(50)   NULL,
    codigo_postal          VARCHAR(10)   NULL,
    id_empleado_rep_ventas INT           NULL,
    limite_credito         NUMERIC(15,2) NULL,
    fecha_carga            DATETIME      NOT NULL DEFAULT (GETDATE())
);

CREATE TABLE dbo.stg_producto (
    id_producto      INT           NOT NULL,
    codigo_producto  VARCHAR(15)   NULL,
    nombre           VARCHAR(70)   NULL,
    categoria        INT           NULL,
    dimensiones      VARCHAR(25)   NULL,
    proveedor        VARCHAR(50)   NULL,
    cantidad_en_stock SMALLINT     NULL,
    precio_venta     NUMERIC(15,2) NULL,
    precio_proveedor NUMERIC(15,2) NULL,
    fecha_carga      DATETIME      NOT NULL DEFAULT (GETDATE())
);

CREATE TABLE dbo.stg_pedido (
    id_pedido      INT          NOT NULL,
    fecha_pedido   DATE         NULL,
    fecha_esperada DATE         NULL,
    fecha_entrega  DATE         NULL,
    estado         VARCHAR(15)  NULL,
    comentarios    VARCHAR(MAX) NULL,
    id_cliente     INT          NULL,
    fecha_carga    DATETIME     NOT NULL DEFAULT (GETDATE())
);

CREATE TABLE dbo.stg_detalle_pedido (
    id_detalle_pedido INT           NOT NULL,
    id_pedido         INT           NULL,
    id_producto       INT           NULL,
    cantidad          INT           NULL,
    precio_unidad     NUMERIC(15,2) NULL,
    numero_linea      SMALLINT      NULL,
    fecha_carga       DATETIME      NOT NULL DEFAULT (GETDATE())
);

CREATE TABLE dbo.stg_pago (
    id_pago        INT           NOT NULL,
    id_cliente     INT           NULL,
    forma_pago     VARCHAR(40)   NULL,
    id_transaccion VARCHAR(50)   NULL,
    fecha_pago     DATE          NULL,
    total          NUMERIC(15,2) NULL,
    fecha_carga    DATETIME      NOT NULL DEFAULT (GETDATE())
);

-- Bitacora de ejecucion del ETL (conciliacion de filas por etapa y tabla)
CREATE TABLE dbo.etl_log (
    id_log          INT         IDENTITY(1,1) NOT NULL PRIMARY KEY,
    etapa           VARCHAR(20) NOT NULL,
    tabla           VARCHAR(50) NOT NULL,
    filas_origen    INT         NULL,
    filas_destino   INT         NULL,
    resultado       VARCHAR(10) NOT NULL,
    fecha_ejecucion DATETIME    NOT NULL DEFAULT (GETDATE())
);

-- Registro de incidencias de calidad de datos detectadas en la transformacion
CREATE TABLE dbo.dq_incidencias (
    id_incidencia INT          IDENTITY(1,1) NOT NULL PRIMARY KEY,
    regla         VARCHAR(10)  NOT NULL,
    tabla         VARCHAR(50)  NOT NULL,
    id_registro   VARCHAR(50)  NULL,
    descripcion   VARCHAR(200) NOT NULL,
    accion        VARCHAR(120) NOT NULL,
    fecha         DATETIME     NOT NULL DEFAULT (GETDATE())
);
GO
