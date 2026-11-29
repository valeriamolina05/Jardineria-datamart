/* =====================================================================
   05_Crear_DataMart.sql
   Crea la base DM_Jardineria con el modelo ESTRELLA (constelacion de
   dos hechos que comparten dimensiones):

        dim_tiempo   dim_cliente   dim_producto   dim_empleado   dim_estado_pedido
              \          |             |              |              /
               +------------- fact_ventas  (grano: linea de pedido) -+
        dim_tiempo ----- fact_pagos <----- dim_cliente  (grano: pago)

   - dim_tiempo participa en fact_ventas con dos roles (fecha de pedido y
     fecha de entrega) y en fact_pagos con el rol fecha de pago.
   - Claves sustitutas (sk_*) autonumericas; la clave de negocio de origen
     se conserva como id_*_origen (UNIQUE).
   - El miembro "-1" de dim_tiempo representa "Sin fecha / no entregado".
   ===================================================================== */
IF DB_ID('DM_Jardineria') IS NULL
    CREATE DATABASE DM_Jardineria;
GO

USE DM_Jardineria;
GO

DROP TABLE IF EXISTS dbo.fact_pagos;
DROP TABLE IF EXISTS dbo.fact_ventas;
DROP TABLE IF EXISTS dbo.dim_estado_pedido;
DROP TABLE IF EXISTS dbo.dim_empleado;
DROP TABLE IF EXISTS dbo.dim_producto;
DROP TABLE IF EXISTS dbo.dim_cliente;
DROP TABLE IF EXISTS dbo.dim_tiempo;
GO

/* ------------------------- DIMENSIONES ------------------------- */
CREATE TABLE dbo.dim_tiempo (
    sk_tiempo     INT          NOT NULL PRIMARY KEY,   -- AAAAMMDD; -1 = sin fecha
    fecha         DATE         NULL,
    anio          INT          NOT NULL,
    trimestre     INT          NOT NULL,
    mes           INT          NOT NULL,
    nombre_mes    VARCHAR(12)  NOT NULL,
    anio_mes      INT          NOT NULL,               -- AAAAMM
    dia           INT          NOT NULL,
    dia_semana    INT          NOT NULL,               -- 1 = lunes ... 7 = domingo
    nombre_dia    VARCHAR(12)  NOT NULL,
    es_fin_semana INT          NOT NULL
);

CREATE TABLE dbo.dim_cliente (
    sk_cliente        INT           IDENTITY(1,1) NOT NULL PRIMARY KEY,
    id_cliente_origen INT           NOT NULL UNIQUE,
    nombre_cliente    NVARCHAR(100) NOT NULL,
    nombre_contacto   NVARCHAR(100) NOT NULL,
    telefono          VARCHAR(30)   NULL,
    direccion         NVARCHAR(150) NULL,
    ciudad            NVARCHAR(60)  NOT NULL,
    region            NVARCHAR(60)  NOT NULL,
    pais              NVARCHAR(60)  NOT NULL,
    codigo_postal     VARCHAR(10)   NULL,
    limite_credito    DECIMAL(15,2) NOT NULL,
    segmento_credito  VARCHAR(10)   NOT NULL
);

CREATE TABLE dbo.dim_producto (
    sk_producto           INT           IDENTITY(1,1) NOT NULL PRIMARY KEY,
    id_producto_origen    INT           NOT NULL UNIQUE,
    codigo_producto       VARCHAR(15)   NOT NULL,
    nombre                NVARCHAR(100) NOT NULL,
    categoria             NVARCHAR(50)  NOT NULL,
    proveedor             NVARCHAR(60)  NOT NULL,
    dimensiones           NVARCHAR(25)  NOT NULL,
    cantidad_en_stock     INT           NOT NULL,
    precio_venta_lista    DECIMAL(15,2) NOT NULL,
    precio_proveedor      DECIMAL(15,2) NULL,
    margen_unitario_lista DECIMAL(15,2) NULL,
    margen_pct_lista      DECIMAL(9,2)  NULL,
    rango_precio          VARCHAR(15)   NOT NULL
);

CREATE TABLE dbo.dim_empleado (
    sk_empleado         INT           IDENTITY(1,1) NOT NULL PRIMARY KEY,
    id_empleado_origen  INT           NOT NULL UNIQUE,
    nombre_completo     NVARCHAR(150) NOT NULL,
    puesto              NVARCHAR(60)  NOT NULL,
    email               VARCHAR(100)  NULL,
    extension           VARCHAR(10)   NULL,
    nombre_jefe         NVARCHAR(150) NOT NULL,
    codigo_oficina      VARCHAR(10)   NOT NULL,
    ciudad_oficina      NVARCHAR(60)  NOT NULL,
    pais_oficina        NVARCHAR(60)  NOT NULL,
    region_oficina      NVARCHAR(60)  NOT NULL
);

CREATE TABLE dbo.dim_estado_pedido (
    sk_estado_pedido  INT          IDENTITY(1,1) NOT NULL PRIMARY KEY,
    estado            VARCHAR(15)  NOT NULL UNIQUE,
    es_venta_efectiva INT          NOT NULL      -- 0 = Rechazado (no cuenta como venta)
);

/* ---------------------------- HECHOS ---------------------------- */
CREATE TABLE dbo.fact_ventas (
    sk_venta             INT           IDENTITY(1,1) NOT NULL PRIMARY KEY,
    sk_tiempo_pedido     INT           NOT NULL,
    sk_tiempo_entrega    INT           NOT NULL,
    sk_cliente           INT           NOT NULL,
    sk_producto          INT           NOT NULL,
    sk_empleado          INT           NOT NULL,   -- representante de ventas del cliente
    sk_estado_pedido     INT           NOT NULL,
    id_pedido            INT           NOT NULL,   -- dimension degenerada
    id_detalle_pedido    INT           NOT NULL,   -- dimension degenerada
    numero_linea         INT           NOT NULL,
    cantidad             INT           NOT NULL,
    precio_unidad        DECIMAL(15,2) NOT NULL,
    importe_venta        DECIMAL(15,2) NOT NULL,
    costo_total          DECIMAL(15,2) NULL,
    margen_bruto         DECIMAL(15,2) NULL,
    dias_retraso_entrega INT           NULL,
    ind_fechas_validas   INT           NOT NULL,
    ind_precio_atipico   INT           NOT NULL,   -- 1 = precio muy inferior al de lista (ver DQ12)
    CONSTRAINT fk_fv_tiempo_pedido  FOREIGN KEY (sk_tiempo_pedido)  REFERENCES dbo.dim_tiempo (sk_tiempo),
    CONSTRAINT fk_fv_tiempo_entrega FOREIGN KEY (sk_tiempo_entrega) REFERENCES dbo.dim_tiempo (sk_tiempo),
    CONSTRAINT fk_fv_cliente        FOREIGN KEY (sk_cliente)        REFERENCES dbo.dim_cliente (sk_cliente),
    CONSTRAINT fk_fv_producto       FOREIGN KEY (sk_producto)       REFERENCES dbo.dim_producto (sk_producto),
    CONSTRAINT fk_fv_empleado       FOREIGN KEY (sk_empleado)       REFERENCES dbo.dim_empleado (sk_empleado),
    CONSTRAINT fk_fv_estado         FOREIGN KEY (sk_estado_pedido)  REFERENCES dbo.dim_estado_pedido (sk_estado_pedido)
);

CREATE TABLE dbo.fact_pagos (
    sk_pago          INT           IDENTITY(1,1) NOT NULL PRIMARY KEY,
    sk_tiempo_pago   INT           NOT NULL,
    sk_cliente       INT           NOT NULL,
    id_pago_origen   INT           NOT NULL UNIQUE,
    id_transaccion   VARCHAR(50)   NOT NULL,         -- dimension degenerada
    forma_pago       VARCHAR(40)   NOT NULL,
    total_pago       DECIMAL(15,2) NOT NULL,
    CONSTRAINT fk_fp_tiempo  FOREIGN KEY (sk_tiempo_pago) REFERENCES dbo.dim_tiempo (sk_tiempo),
    CONSTRAINT fk_fp_cliente FOREIGN KEY (sk_cliente)     REFERENCES dbo.dim_cliente (sk_cliente)
);

-- Indices de apoyo a las consultas analiticas
CREATE INDEX ix_fv_producto ON dbo.fact_ventas (sk_producto);
CREATE INDEX ix_fv_cliente  ON dbo.fact_ventas (sk_cliente);
CREATE INDEX ix_fv_tiempo   ON dbo.fact_ventas (sk_tiempo_pedido);
CREATE INDEX ix_fp_cliente  ON dbo.fact_pagos  (sk_cliente);
GO
