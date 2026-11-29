/* =====================================================================
   04_Transformacion_Staging.sql
   ETAPA 2 - TRANSFORMACION (dentro de Staging_Jardineria)
   Entrada : stg_*  (copia fiel del origen)
   Salida  : trf_*  (datos limpios, normalizados y enriquecidos, con la
                     forma que necesita el Data Mart) + dq_incidencias

   Tecnicas aplicadas
     LIMPIEZA       : espacios sobrantes, cadenas vacias -> NULL, caracteres
                      corruptos de codificacion (mojibake), duplicados
                      (cliente y detalle_pedido), fechas incoherentes.
     NORMALIZACION  : paises y regiones con un unico nombre estandar,
                      nombres completos, e-mail en minusculas.
     ENRIQUECIMIENTO: segmento de credito, rango de precio, margen unitario,
                      importe de linea, costo, margen bruto, dias de retraso
                      en la entrega e indicador de fechas validas.
   ===================================================================== */
USE Staging_Jardineria;
GO

DROP TABLE IF EXISTS dbo.trf_pago;
DROP TABLE IF EXISTS dbo.trf_detalle;
DROP TABLE IF EXISTS dbo.trf_pedido;
DROP TABLE IF EXISTS dbo.trf_producto;
DROP TABLE IF EXISTS dbo.trf_cliente;
DROP TABLE IF EXISTS dbo.trf_empleado;
DROP TABLE IF EXISTS dbo.trf_oficina;
DROP TABLE IF EXISTS dbo.map_region;
DROP TABLE IF EXISTS dbo.map_pais;
TRUNCATE TABLE dbo.dq_incidencias;
GO

/* ---------- 1. Tablas de equivalencias (normalizacion) ---------- */
CREATE TABLE dbo.map_pais (
    pais_origen   NVARCHAR(60) NOT NULL PRIMARY KEY,
    pais_estandar NVARCHAR(60) NOT NULL
);
INSERT INTO dbo.map_pais (pais_origen, pais_estandar) VALUES
    (N'Spain',          N'España'),
    (N'España',         N'España'),
    (N'USA',            N'Estados Unidos'),
    (N'EEUU',           N'Estados Unidos'),
    (N'France',         N'Francia'),
    (N'Francia',        N'Francia'),
    (N'United Kingdom', N'Reino Unido'),
    (N'Inglaterra',     N'Reino Unido'),
    (N'Australia',      N'Australia'),
    (N'Japón',          N'Japón');

CREATE TABLE dbo.map_region (
    region_origen   NVARCHAR(60) NOT NULL PRIMARY KEY,
    region_estandar NVARCHAR(60) NOT NULL
);
INSERT INTO dbo.map_region (region_origen, region_estandar) VALUES
    (N'Fuenlabrada',       N'Madrid'),
    (N'Islas Canarias',    N'Canarias'),
    (N'Barcelona',         N'Cataluña'),
    (N'Cadiz',             N'Andalucía'),
    (N'Miami',             N'Florida'),
    (N'Castilla-LaMancha', N'Castilla-La Mancha');
GO

/* ---------- 2. Estructura de las tablas transformadas ---------- */
CREATE TABLE dbo.trf_oficina (
    id_oficina       INT           NOT NULL PRIMARY KEY,
    codigo_oficina   VARCHAR(10)   NOT NULL,
    ciudad           NVARCHAR(60)  NOT NULL,
    pais             NVARCHAR(60)  NOT NULL,
    region           NVARCHAR(60)  NOT NULL
);

CREATE TABLE dbo.trf_empleado (
    id_empleado      INT           NOT NULL PRIMARY KEY,
    nombre_completo  NVARCHAR(150) NOT NULL,
    puesto           NVARCHAR(60)  NOT NULL,
    email            VARCHAR(100)  NULL,
    extension        VARCHAR(10)   NULL,
    id_oficina       INT           NOT NULL,
    codigo_oficina   VARCHAR(10)   NOT NULL,
    ciudad_oficina   NVARCHAR(60)  NOT NULL,
    pais_oficina     NVARCHAR(60)  NOT NULL,
    region_oficina   NVARCHAR(60)  NOT NULL,
    id_jefe          INT           NULL,
    nombre_jefe      NVARCHAR(150) NOT NULL
);

CREATE TABLE dbo.trf_cliente (
    id_cliente_origen      INT           NOT NULL PRIMARY KEY,
    id_cliente_canonico    INT           NOT NULL,
    ind_duplicado          INT           NOT NULL,
    nombre_cliente         NVARCHAR(100) NOT NULL,
    nombre_contacto        NVARCHAR(100) NOT NULL,
    telefono               VARCHAR(30)   NULL,
    direccion              NVARCHAR(150) NULL,
    ciudad                 NVARCHAR(60)  NOT NULL,
    region                 NVARCHAR(60)  NOT NULL,
    pais                   NVARCHAR(60)  NOT NULL,
    codigo_postal          VARCHAR(10)   NULL,
    limite_credito         DECIMAL(15,2) NOT NULL,
    segmento_credito       VARCHAR(10)   NOT NULL,
    id_empleado_rep_ventas INT           NOT NULL
);

CREATE TABLE dbo.trf_producto (
    id_producto       INT           NOT NULL PRIMARY KEY,
    codigo_producto   VARCHAR(15)   NOT NULL,
    nombre            NVARCHAR(100) NOT NULL,
    id_categoria      INT           NOT NULL,
    categoria         NVARCHAR(50)  NOT NULL,
    proveedor         NVARCHAR(60)  NOT NULL,
    dimensiones       NVARCHAR(25)  NOT NULL,
    cantidad_en_stock INT           NOT NULL,
    precio_venta      DECIMAL(15,2) NOT NULL,
    precio_proveedor  DECIMAL(15,2) NULL,
    margen_unitario   DECIMAL(15,2) NULL,
    margen_pct        DECIMAL(9,2)  NULL,
    rango_precio      VARCHAR(15)   NOT NULL
);

CREATE TABLE dbo.trf_pedido (
    id_pedido           INT         NOT NULL PRIMARY KEY,
    fecha_pedido        DATE        NOT NULL,
    fecha_esperada      DATE        NOT NULL,
    fecha_entrega       DATE        NULL,
    estado              VARCHAR(15) NOT NULL,
    id_cliente_origen   INT         NOT NULL,
    id_cliente_canonico INT         NOT NULL,
    ind_fechas_validas  INT         NOT NULL,
    dias_retraso        INT         NULL
);

CREATE TABLE dbo.trf_detalle (
    id_detalle_pedido INT           NOT NULL PRIMARY KEY,
    id_pedido         INT           NOT NULL,
    id_producto       INT           NOT NULL,
    numero_linea      INT           NOT NULL,
    cantidad          INT           NOT NULL,
    precio_unidad     DECIMAL(15,2) NOT NULL,
    importe_venta     DECIMAL(15,2) NOT NULL,
    costo_total       DECIMAL(15,2) NULL,
    margen_bruto      DECIMAL(15,2) NULL,
    ind_precio_atipico INT          NOT NULL
);

CREATE TABLE dbo.trf_pago (
    id_pago             INT           NOT NULL PRIMARY KEY,
    id_cliente_origen   INT           NOT NULL,
    id_cliente_canonico INT           NOT NULL,
    forma_pago          VARCHAR(40)   NOT NULL,
    id_transaccion      VARCHAR(50)   NOT NULL,
    fecha_pago          DATE          NOT NULL,
    total               DECIMAL(15,2) NOT NULL
);
GO

/* ---------- 3. Transformacion: oficina y empleado ---------- */
INSERT INTO dbo.trf_oficina (id_oficina, codigo_oficina, ciudad, pais, region)
SELECT o.id_oficina,
       LTRIM(RTRIM(o.descripcion)),
       LTRIM(RTRIM(o.ciudad)),
       COALESCE(mp.pais_estandar, LTRIM(RTRIM(o.pais))),
       COALESCE(mr.region_estandar, NULLIF(LTRIM(RTRIM(o.region)), ''), N'Sin región')
FROM dbo.stg_oficina o
LEFT JOIN dbo.map_pais   mp ON mp.pais_origen   = LTRIM(RTRIM(o.pais))
LEFT JOIN dbo.map_region mr ON mr.region_origen = LTRIM(RTRIM(o.region));

INSERT INTO dbo.trf_empleado
       (id_empleado, nombre_completo, puesto, email, extension, id_oficina, codigo_oficina,
        ciudad_oficina, pais_oficina, region_oficina, id_jefe, nombre_jefe)
SELECT e.id_empleado,
       CONCAT_WS(' ', NULLIF(LTRIM(RTRIM(e.nombre)), ''), NULLIF(LTRIM(RTRIM(e.apellido1)), ''), NULLIF(LTRIM(RTRIM(e.apellido2)), '')),
       COALESCE(NULLIF(LTRIM(RTRIM(e.puesto)), ''), N'Sin puesto'),
       LOWER(LTRIM(RTRIM(e.email))),
       e.extension,
       e.id_oficina, o.codigo_oficina, o.ciudad, o.pais, o.region,
       e.id_jefe,
       COALESCE(NULLIF(CONCAT_WS(' ', NULLIF(LTRIM(RTRIM(j.nombre)), ''), NULLIF(LTRIM(RTRIM(j.apellido1)), ''), NULLIF(LTRIM(RTRIM(j.apellido2)), '')), ''), N'Sin jefe (nivel máximo)')
FROM dbo.stg_empleado e
JOIN dbo.trf_oficina o        ON o.id_oficina = e.id_oficina
LEFT JOIN dbo.stg_empleado j  ON j.id_empleado = e.id_jefe;
GO

/* ---------- 4. Transformacion: cliente (deduplicacion + normalizacion) ----------
   Regla de duplicado: mismo nombre de cliente + telefono + ciudad.
   Se conserva el menor id_cliente como "canonico"; los demas se marcan
   ind_duplicado = 1 y sus pedidos/pagos se reasignan al canonico.            */
INSERT INTO dbo.trf_cliente
       (id_cliente_origen, id_cliente_canonico, ind_duplicado, nombre_cliente, nombre_contacto, telefono,
        direccion, ciudad, region, pais, codigo_postal, limite_credito, segmento_credito, id_empleado_rep_ventas)
SELECT x.id_cliente,
       x.id_canonico,
       CASE WHEN x.id_cliente <> x.id_canonico THEN 1 ELSE 0 END,
       LTRIM(RTRIM(x.nombre_cliente)),
       COALESCE(NULLIF(CONCAT_WS(' ', NULLIF(LTRIM(RTRIM(x.nombre_contacto)), ''), NULLIF(LTRIM(RTRIM(x.apellido_contacto)), '')), ''), N'Sin contacto'),
       LTRIM(RTRIM(x.telefono)),
       CONCAT_WS(', ', NULLIF(LTRIM(RTRIM(x.linea_direccion1)), ''), NULLIF(LTRIM(RTRIM(x.linea_direccion2)), '')),
       LTRIM(RTRIM(x.ciudad)),
       COALESCE(mr.region_estandar, NULLIF(LTRIM(RTRIM(x.region)), ''), N'Sin región'),
       COALESCE(mp.pais_estandar, LTRIM(RTRIM(x.pais)), N'Sin país'),
       LTRIM(RTRIM(x.codigo_postal)),
       COALESCE(x.limite_credito, 0),
       CASE WHEN COALESCE(x.limite_credito, 0) < 10000 THEN 'Bajo'
            WHEN COALESCE(x.limite_credito, 0) < 50000 THEN 'Medio'
            ELSE 'Alto' END,
       x.id_empleado_rep_ventas
FROM (SELECT c.*,
             MIN(c.id_cliente) OVER (PARTITION BY UPPER(LTRIM(RTRIM(c.nombre_cliente))),
                                                  LTRIM(RTRIM(c.telefono)),
                                                  UPPER(LTRIM(RTRIM(c.ciudad)))) AS id_canonico
      FROM dbo.stg_cliente c) x
LEFT JOIN dbo.map_pais   mp ON mp.pais_origen   = LTRIM(RTRIM(x.pais))
LEFT JOIN dbo.map_region mr ON mr.region_origen = LTRIM(RTRIM(x.region));
GO

/* ---------- 5. Transformacion: producto ---------- */
INSERT INTO dbo.trf_producto
       (id_producto, codigo_producto, nombre, id_categoria, categoria, proveedor, dimensiones,
        cantidad_en_stock, precio_venta, precio_proveedor, margen_unitario, margen_pct, rango_precio)
SELECT p.id_producto,
       LTRIM(RTRIM(p.codigo_producto)),
       LTRIM(RTRIM(p.nombre)),
       p.categoria,
       LTRIM(RTRIM(c.desc_categoria)),
       COALESCE(NULLIF(LTRIM(RTRIM(p.proveedor)), ''), N'Sin proveedor'),
       COALESCE(NULLIF(LTRIM(RTRIM(p.dimensiones)), ''), N'No definido'),
       p.cantidad_en_stock,
       p.precio_venta,
       p.precio_proveedor,
       p.precio_venta - p.precio_proveedor,
       CASE WHEN p.precio_venta > 0
            THEN ROUND((p.precio_venta - p.precio_proveedor) * 100.0 / p.precio_venta, 2) END,
       CASE WHEN p.precio_venta < 10 THEN 'Economico'
            WHEN p.precio_venta < 50 THEN 'Medio'
            ELSE 'Premium' END
FROM dbo.stg_producto p
JOIN dbo.stg_categoria_producto c ON c.id_categoria = p.categoria;
GO

/* ---------- 6. Transformacion: pedido (validacion de fechas) ----------
   - fecha_entrega solo es valida si el pedido esta 'Entregado' y no es
     anterior a la fecha del pedido; en otro caso se deja NULL.
   - ind_fechas_validas = 0 si: fecha_esperada < fecha_pedido, o un pedido
     'Entregado' sin fecha de entrega valida.
   - dias_retraso = fecha_entrega - fecha_esperada (solo si las fechas son validas). */
INSERT INTO dbo.trf_pedido
       (id_pedido, fecha_pedido, fecha_esperada, fecha_entrega, estado, id_cliente_origen,
        id_cliente_canonico, ind_fechas_validas, dias_retraso)
SELECT y.id_pedido, y.fecha_pedido, y.fecha_esperada, y.fecha_entrega_ok, y.estado, y.id_cliente,
       y.id_canonico, y.ind_fechas_validas,
       CASE WHEN y.fecha_entrega_ok IS NOT NULL AND y.ind_fechas_validas = 1
            THEN DATEDIFF(day, y.fecha_esperada, y.fecha_entrega_ok) END
FROM (
    SELECT p.id_pedido, p.fecha_pedido, p.fecha_esperada, LTRIM(RTRIM(p.estado)) AS estado, p.id_cliente,
           c.id_cliente_canonico AS id_canonico,
           CASE WHEN LTRIM(RTRIM(p.estado)) = 'Entregado' AND p.fecha_entrega >= p.fecha_pedido
                THEN p.fecha_entrega END AS fecha_entrega_ok,
           CASE WHEN p.fecha_esperada < p.fecha_pedido THEN 0
                WHEN LTRIM(RTRIM(p.estado)) = 'Entregado'
                     AND (p.fecha_entrega IS NULL OR p.fecha_entrega < p.fecha_pedido) THEN 0
                ELSE 1 END AS ind_fechas_validas
    FROM dbo.stg_pedido p
    JOIN dbo.trf_cliente c ON c.id_cliente_origen = p.id_cliente
) y;
GO

/* ---------- 7. Transformacion: detalle_pedido (deduplicacion + medidas) ----------
   - Se elimina el duplicado exacto (mismo pedido, producto, cantidad, precio y linea).
   - ind_precio_atipico = 1 cuando precio_unidad es inferior al 50% del precio de
     lista del producto (posible error de captura). La fila NO se elimina para que
     los ingresos concilien con el origen; solo se marca para excluirla de margenes. */
INSERT INTO dbo.trf_detalle
       (id_detalle_pedido, id_pedido, id_producto, numero_linea, cantidad, precio_unidad,
        importe_venta, costo_total, margen_bruto, ind_precio_atipico)
SELECT d.id_detalle_pedido, d.id_pedido, d.id_producto, d.numero_linea, d.cantidad, d.precio_unidad,
       d.cantidad * d.precio_unidad,
       d.cantidad * p.precio_proveedor,
       d.cantidad * d.precio_unidad - d.cantidad * p.precio_proveedor,
       CASE WHEN d.precio_unidad < 0.5 * p.precio_venta THEN 1 ELSE 0 END
FROM (SELECT s.*,
             ROW_NUMBER() OVER (PARTITION BY s.id_pedido, s.id_producto, s.cantidad, s.precio_unidad, s.numero_linea
                                ORDER BY s.id_detalle_pedido) AS rn
      FROM dbo.stg_detalle_pedido s) d
JOIN dbo.trf_producto p ON p.id_producto = d.id_producto
WHERE d.rn = 1;
GO

/* ---------- 8. Transformacion: pago ---------- */
INSERT INTO dbo.trf_pago
       (id_pago, id_cliente_origen, id_cliente_canonico, forma_pago, id_transaccion, fecha_pago, total)
SELECT p.id_pago, p.id_cliente, c.id_cliente_canonico,
       LTRIM(RTRIM(p.forma_pago)), LTRIM(RTRIM(p.id_transaccion)), p.fecha_pago, p.total
FROM dbo.stg_pago p
JOIN dbo.trf_cliente c ON c.id_cliente_origen = p.id_cliente;
GO

/* ---------- 9. Limpieza de caracteres corruptos (mojibake) ----------
   Patrones detectados: Ã§ -> ç | Ã¨ -> è | Âª -> ª | Ã“ -> Ó               */
UPDATE dbo.trf_cliente
SET nombre_cliente = REPLACE(REPLACE(REPLACE(REPLACE(nombre_cliente, N'Ã§', N'ç'), N'Ã¨', N'è'), N'Âª', N'ª'), N'Ã“', N'Ó'),
    nombre_contacto = REPLACE(REPLACE(REPLACE(REPLACE(nombre_contacto, N'Ã§', N'ç'), N'Ã¨', N'è'), N'Âª', N'ª'), N'Ã“', N'Ó'),
    direccion = REPLACE(REPLACE(REPLACE(REPLACE(direccion, N'Ã§', N'ç'), N'Ã¨', N'è'), N'Âª', N'ª'), N'Ã“', N'Ó'),
    ciudad = REPLACE(REPLACE(REPLACE(REPLACE(ciudad, N'Ã§', N'ç'), N'Ã¨', N'è'), N'Âª', N'ª'), N'Ã“', N'Ó');

UPDATE dbo.trf_producto
SET nombre = REPLACE(REPLACE(REPLACE(REPLACE(nombre, N'Ã§', N'ç'), N'Ã¨', N'è'), N'Âª', N'ª'), N'Ã“', N'Ó'),
    proveedor = REPLACE(REPLACE(REPLACE(REPLACE(proveedor, N'Ã§', N'ç'), N'Ã¨', N'è'), N'Âª', N'ª'), N'Ã“', N'Ó');

-- Caracter de escape sobrante: Aurea nana con \" -> "
UPDATE dbo.trf_producto
SET nombre = REPLACE(nombre, N'\"', N'"');
GO

/* ---------- 10. Registro de incidencias de calidad de datos ---------- */
INSERT INTO dbo.dq_incidencias (regla, tabla, id_registro, descripcion, accion)
SELECT 'DQ01', 'cliente', CAST(id_cliente_origen AS VARCHAR(20)),
       CONCAT('Cliente duplicado de id ', id_cliente_canonico, ' (mismo nombre, telefono y ciudad)'),
       'Se consolida en el cliente canonico; pedidos y pagos se reasignan'
FROM dbo.trf_cliente WHERE ind_duplicado = 1;

INSERT INTO dbo.dq_incidencias (regla, tabla, id_registro, descripcion, accion)
SELECT 'DQ02', 'detalle_pedido', CAST(d.id_detalle_pedido AS VARCHAR(20)),
       CONCAT('Linea de detalle duplicada exacta (pedido ', d.id_pedido, ', producto ', d.id_producto, ')'),
       'Se elimina la fila repetida (se conserva la primera)'
FROM dbo.stg_detalle_pedido d
WHERE NOT EXISTS (SELECT 1 FROM dbo.trf_detalle t WHERE t.id_detalle_pedido = d.id_detalle_pedido);

INSERT INTO dbo.dq_incidencias (regla, tabla, id_registro, descripcion, accion)
SELECT 'DQ12', 'detalle_pedido', CAST(d.id_detalle_pedido AS VARCHAR(20)),
       CONCAT('Precio unitario ', d.precio_unidad, ' muy inferior al precio de lista ', p.precio_venta,
              ' (producto ', d.id_producto, ')'),
       'Se conserva la venta y se marca ind_precio_atipico = 1 (se excluye de margenes)'
FROM dbo.trf_detalle d
JOIN dbo.trf_producto p ON p.id_producto = d.id_producto
WHERE d.ind_precio_atipico = 1;

INSERT INTO dbo.dq_incidencias (regla, tabla, id_registro, descripcion, accion)
SELECT 'DQ03', 'pedido', CAST(id_pedido AS VARCHAR(20)),
       'Pedido en estado Entregado sin fecha de entrega',
       'fecha_entrega queda NULL e ind_fechas_validas = 0'
FROM dbo.stg_pedido WHERE estado = 'Entregado' AND fecha_entrega IS NULL;

INSERT INTO dbo.dq_incidencias (regla, tabla, id_registro, descripcion, accion)
SELECT 'DQ04', 'pedido', CAST(id_pedido AS VARCHAR(20)),
       'fecha_esperada anterior a fecha_pedido',
       'ind_fechas_validas = 0; no se calcula retraso'
FROM dbo.stg_pedido WHERE fecha_esperada < fecha_pedido;

INSERT INTO dbo.dq_incidencias (regla, tabla, id_registro, descripcion, accion)
SELECT 'DQ05', 'pedido', CAST(id_pedido AS VARCHAR(20)),
       'fecha_entrega anterior a fecha_pedido',
       'fecha_entrega se anula (NULL); ind_fechas_validas = 0'
FROM dbo.stg_pedido WHERE fecha_entrega < fecha_pedido AND estado = 'Entregado';

INSERT INTO dbo.dq_incidencias (regla, tabla, id_registro, descripcion, accion)
SELECT 'DQ06', 'pedido', CAST(id_pedido AS VARCHAR(20)),
       CONCAT('fecha_entrega informada en pedido con estado ', estado),
       'fecha_entrega se anula (NULL): el pedido no fue entregado'
FROM dbo.stg_pedido WHERE fecha_entrega IS NOT NULL AND estado <> 'Entregado';

INSERT INTO dbo.dq_incidencias (regla, tabla, id_registro, descripcion, accion)
SELECT 'DQ07', 'cliente', CAST(id_cliente AS VARCHAR(20)),
       'Texto con caracteres corruptos de codificacion',
       'Corregido con REPLACE (Ã§, Ã¨, Âª, Ã“)'
FROM dbo.stg_cliente
WHERE CONCAT_WS('|', nombre_cliente, nombre_contacto, apellido_contacto, linea_direccion1, linea_direccion2, ciudad) LIKE N'%Ã%' COLLATE Latin1_General_BIN
   OR CONCAT_WS('|', nombre_cliente, nombre_contacto, apellido_contacto, linea_direccion1, linea_direccion2, ciudad) LIKE N'%Â%' COLLATE Latin1_General_BIN;

INSERT INTO dbo.dq_incidencias (regla, tabla, id_registro, descripcion, accion)
SELECT 'DQ07', 'producto', CAST(id_producto AS VARCHAR(20)),
       'Texto con caracteres corruptos de codificacion',
       'Corregido con REPLACE (Ã§, Ã¨, Âª, Ã“)'
FROM dbo.stg_producto
WHERE CONCAT_WS('|', nombre, proveedor) LIKE N'%Ã%' COLLATE Latin1_General_BIN
   OR CONCAT_WS('|', nombre, proveedor) LIKE N'%Â%' COLLATE Latin1_General_BIN;

INSERT INTO dbo.dq_incidencias (regla, tabla, id_registro, descripcion, accion)
SELECT 'DQ13', 'producto', CAST(id_producto AS VARCHAR(20)),
       'Nombre con caracter de escape sobrante (\" en lugar de ")',
       'Corregido con REPLACE'
FROM dbo.stg_producto
WHERE nombre LIKE N'%\"%';

INSERT INTO dbo.dq_incidencias (regla, tabla, id_registro, descripcion, accion)
SELECT 'DQ08', 'cliente', CAST(c.id_cliente AS VARCHAR(20)),
       CONCAT('Pais con nombre no estandar: ', c.pais), CONCAT('Estandarizado a ', m.pais_estandar)
FROM dbo.stg_cliente c
JOIN dbo.map_pais m ON m.pais_origen = LTRIM(RTRIM(c.pais))
WHERE m.pais_origen <> m.pais_estandar;

INSERT INTO dbo.dq_incidencias (regla, tabla, id_registro, descripcion, accion)
SELECT 'DQ08', 'oficina', CAST(o.id_oficina AS VARCHAR(20)),
       CONCAT('Pais con nombre no estandar: ', o.pais), CONCAT('Estandarizado a ', m.pais_estandar)
FROM dbo.stg_oficina o
JOIN dbo.map_pais m ON m.pais_origen = LTRIM(RTRIM(o.pais))
WHERE m.pais_origen <> m.pais_estandar;

INSERT INTO dbo.dq_incidencias (regla, tabla, id_registro, descripcion, accion)
SELECT 'DQ09', 'cliente', CAST(c.id_cliente AS VARCHAR(20)),
       CONCAT('Region inconsistente o ausente: ', COALESCE(NULLIF(LTRIM(RTRIM(c.region)), ''), '(vacia)')),
       CONCAT('Estandarizada a ', r.region)
FROM dbo.stg_cliente c
JOIN dbo.trf_cliente r ON r.id_cliente_origen = c.id_cliente
WHERE c.region IS NULL OR LTRIM(RTRIM(c.region)) <> r.region;

INSERT INTO dbo.dq_incidencias (regla, tabla, id_registro, descripcion, accion)
SELECT 'DQ09', 'oficina', CAST(o.id_oficina AS VARCHAR(20)),
       CONCAT('Region inconsistente: ', o.region), CONCAT('Estandarizada a ', r.region)
FROM dbo.stg_oficina o
JOIN dbo.trf_oficina r ON r.id_oficina = o.id_oficina
WHERE LTRIM(RTRIM(o.region)) <> r.region;

INSERT INTO dbo.dq_incidencias (regla, tabla, id_registro, descripcion, accion)
SELECT 'DQ10', 'producto', CAST(id_producto AS VARCHAR(20)),
       'Espacios sobrantes al inicio o final del texto',
       'Eliminados con LTRIM/RTRIM'
FROM dbo.stg_producto
WHERE DATALENGTH(nombre)          <> DATALENGTH(LTRIM(RTRIM(nombre)))
   OR DATALENGTH(proveedor)       <> DATALENGTH(LTRIM(RTRIM(proveedor)))
   OR DATALENGTH(codigo_producto) <> DATALENGTH(LTRIM(RTRIM(codigo_producto)));

INSERT INTO dbo.dq_incidencias (regla, tabla, id_registro, descripcion, accion)
SELECT 'DQ11', 'oficina', CAST(id_oficina AS VARCHAR(20)),
       'linea_direccion2 con cadena vacia en lugar de NULL',
       'Se trata como dato ausente'
FROM dbo.stg_oficina
WHERE linea_direccion2 IS NOT NULL AND LTRIM(RTRIM(linea_direccion2)) = '';

INSERT INTO dbo.dq_incidencias (regla, tabla, id_registro, descripcion, accion)
SELECT 'DQ11', 'producto', CAST(id_producto AS VARCHAR(20)),
       'dimensiones con cadena vacia',
       'Se reemplaza por "No definido"'
FROM dbo.stg_producto
WHERE dimensiones IS NOT NULL AND LTRIM(RTRIM(dimensiones)) = '';
GO

/* ---------- 11. Conciliacion de la transformacion ---------- */
INSERT INTO dbo.etl_log (etapa, tabla, filas_origen, filas_destino, resultado)
SELECT 'TRANSFORMACION', x.tabla, x.origen, x.destino,
       CASE WHEN x.origen = x.destino THEN 'OK' ELSE 'ERROR' END
FROM (
    SELECT 'oficina -> trf_oficina' AS tabla,
           (SELECT COUNT(*) FROM dbo.stg_oficina) AS origen, (SELECT COUNT(*) FROM dbo.trf_oficina) AS destino
    UNION ALL SELECT 'empleado -> trf_empleado',
           (SELECT COUNT(*) FROM dbo.stg_empleado), (SELECT COUNT(*) FROM dbo.trf_empleado)
    UNION ALL SELECT 'cliente -> trf_cliente (todos los ids)',
           (SELECT COUNT(*) FROM dbo.stg_cliente), (SELECT COUNT(*) FROM dbo.trf_cliente)
    UNION ALL SELECT 'producto -> trf_producto',
           (SELECT COUNT(*) FROM dbo.stg_producto), (SELECT COUNT(*) FROM dbo.trf_producto)
    UNION ALL SELECT 'pedido -> trf_pedido',
           (SELECT COUNT(*) FROM dbo.stg_pedido), (SELECT COUNT(*) FROM dbo.trf_pedido)
    UNION ALL SELECT 'detalle_pedido -> trf_detalle (menos duplicados DQ02)',
           (SELECT COUNT(*) FROM dbo.stg_detalle_pedido) - (SELECT COUNT(*) FROM dbo.dq_incidencias WHERE regla = 'DQ02'),
           (SELECT COUNT(*) FROM dbo.trf_detalle)
    UNION ALL SELECT 'pago -> trf_pago',
           (SELECT COUNT(*) FROM dbo.stg_pago), (SELECT COUNT(*) FROM dbo.trf_pago)
) x;
GO

-- Resumen de incidencias de calidad por regla
SELECT regla, tabla, COUNT(*) AS casos, MIN(accion) AS accion_aplicada
FROM dbo.dq_incidencias
GROUP BY regla, tabla
ORDER BY regla, tabla;
GO

-- Control: no deben quedar caracteres corruptos en las tablas transformadas
SELECT 'trf_cliente con caracteres corruptos' AS control, COUNT(*) AS casos
FROM dbo.trf_cliente
WHERE CONCAT_WS('|', nombre_cliente, nombre_contacto, direccion, ciudad) LIKE N'%Ã%' COLLATE Latin1_General_BIN
   OR CONCAT_WS('|', nombre_cliente, nombre_contacto, direccion, ciudad) LIKE N'%Â%' COLLATE Latin1_General_BIN
UNION ALL
SELECT 'trf_producto con caracteres corruptos', COUNT(*)
FROM dbo.trf_producto
WHERE CONCAT_WS('|', nombre, proveedor) LIKE N'%Ã%' COLLATE Latin1_General_BIN
   OR CONCAT_WS('|', nombre, proveedor) LIKE N'%Â%' COLLATE Latin1_General_BIN;
GO
