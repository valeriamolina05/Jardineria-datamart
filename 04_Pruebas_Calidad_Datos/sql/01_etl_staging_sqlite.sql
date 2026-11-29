/* =====================================================================
   01_etl_staging_sqlite.sql
   Reconstruccion en SQLite de las etapas 1 y 2 del ETL de EA3
   (03_EA3_ETL_DataMart/scripts/03_Extraccion_Staging.sql y
    04_Transformacion_Staging.sql).

   Es una traduccion fiel de las reglas, no un ETL nuevo:
     LTRIM(RTRIM(x))   -> TRIM(x)
     DATEDIFF(day,a,b) -> CAST(julianday(b) - julianday(a) AS INTEGER)
     CONCAT_WS / NULLIF / COALESCE / ROW_NUMBER / MIN() OVER: igual
   Sirve para que las pruebas de calidad puedan ejecutarse de punta a punta
   (origen -> stg_* -> trf_*) y comprobar que el resultado coincide con lo que
   SQL Server produjo (CSV de la carpeta 03_EA3_ETL_DataMart/resultados).
   ===================================================================== */

/* ---------- Etapa 1: extraccion (copia fiel) ---------- */
CREATE TABLE stg_oficina AS
  SELECT ID_oficina AS id_oficina, Descripcion AS descripcion, ciudad, pais, region, codigo_postal,
         telefono, linea_direccion1, linea_direccion2 FROM oficina;
CREATE TABLE stg_empleado AS
  SELECT ID_empleado AS id_empleado, nombre, apellido1, apellido2, extension, email,
         ID_oficina AS id_oficina, ID_jefe AS id_jefe, puesto FROM empleado;
CREATE TABLE stg_categoria_producto AS
  SELECT Id_Categoria AS id_categoria, Desc_Categoria AS desc_categoria, descripcion_texto FROM Categoria_producto;
CREATE TABLE stg_cliente AS
  SELECT ID_cliente AS id_cliente, nombre_cliente, nombre_contacto, apellido_contacto, telefono, fax,
         linea_direccion1, linea_direccion2, ciudad, region, pais, codigo_postal,
         ID_empleado_rep_ventas AS id_empleado_rep_ventas, limite_credito FROM cliente;
CREATE TABLE stg_producto AS
  SELECT ID_producto AS id_producto, CodigoProducto AS codigo_producto, nombre, Categoria AS categoria,
         dimensiones, proveedor, cantidad_en_stock, precio_venta, precio_proveedor FROM producto;
CREATE TABLE stg_pedido AS
  SELECT ID_pedido AS id_pedido, fecha_pedido, fecha_esperada, fecha_entrega, estado, comentarios,
         ID_cliente AS id_cliente FROM pedido;
CREATE TABLE stg_detalle_pedido AS
  SELECT ID_detalle_pedido AS id_detalle_pedido, ID_pedido AS id_pedido, ID_producto AS id_producto,
         cantidad, precio_unidad, numero_linea FROM detalle_pedido;
CREATE TABLE stg_pago AS
  SELECT ID_pago AS id_pago, ID_cliente AS id_cliente, forma_pago, id_transaccion, fecha_pago, total FROM pago;

/* ---------- Etapa 2: transformacion ---------- */
CREATE TABLE map_pais (pais_origen TEXT PRIMARY KEY, pais_estandar TEXT NOT NULL);
INSERT INTO map_pais VALUES
  ('Spain','España'),('España','España'),('USA','Estados Unidos'),('EEUU','Estados Unidos'),
  ('France','Francia'),('Francia','Francia'),('United Kingdom','Reino Unido'),('Inglaterra','Reino Unido'),
  ('Australia','Australia'),('Japón','Japón');

CREATE TABLE map_region (region_origen TEXT PRIMARY KEY, region_estandar TEXT NOT NULL);
INSERT INTO map_region VALUES
  ('Fuenlabrada','Madrid'),('Islas Canarias','Canarias'),('Barcelona','Cataluña'),
  ('Cadiz','Andalucía'),('Miami','Florida'),('Castilla-LaMancha','Castilla-La Mancha');

CREATE TABLE trf_oficina AS
SELECT o.id_oficina,
       TRIM(o.descripcion) AS codigo_oficina,
       TRIM(o.ciudad) AS ciudad,
       COALESCE(mp.pais_estandar, TRIM(o.pais)) AS pais,
       COALESCE(mr.region_estandar, NULLIF(TRIM(o.region), ''), 'Sin región') AS region
FROM stg_oficina o
LEFT JOIN map_pais   mp ON mp.pais_origen   = TRIM(o.pais)
LEFT JOIN map_region mr ON mr.region_origen = TRIM(o.region);

CREATE TABLE trf_empleado AS
SELECT e.id_empleado,
       concat_ws(' ', NULLIF(TRIM(e.nombre), ''), NULLIF(TRIM(e.apellido1), ''), NULLIF(TRIM(e.apellido2), '')) AS nombre_completo,
       COALESCE(NULLIF(TRIM(e.puesto), ''), 'Sin puesto') AS puesto,
       LOWER(TRIM(e.email)) AS email,
       e.extension,
       e.id_oficina, o.codigo_oficina, o.ciudad AS ciudad_oficina, o.pais AS pais_oficina, o.region AS region_oficina,
       e.id_jefe,
       COALESCE(NULLIF(concat_ws(' ', NULLIF(TRIM(j.nombre), ''), NULLIF(TRIM(j.apellido1), ''), NULLIF(TRIM(j.apellido2), '')), ''),
                'Sin jefe (nivel máximo)') AS nombre_jefe
FROM stg_empleado e
JOIN trf_oficina o ON o.id_oficina = e.id_oficina
LEFT JOIN stg_empleado j ON j.id_empleado = e.id_jefe;

CREATE TABLE trf_cliente AS
SELECT x.id_cliente AS id_cliente_origen,
       x.id_canonico AS id_cliente_canonico,
       CASE WHEN x.id_cliente <> x.id_canonico THEN 1 ELSE 0 END AS ind_duplicado,
       TRIM(x.nombre_cliente) AS nombre_cliente,
       COALESCE(NULLIF(concat_ws(' ', NULLIF(TRIM(x.nombre_contacto), ''), NULLIF(TRIM(x.apellido_contacto), '')), ''), 'Sin contacto') AS nombre_contacto,
       TRIM(x.telefono) AS telefono,
       concat_ws(', ', NULLIF(TRIM(x.linea_direccion1), ''), NULLIF(TRIM(x.linea_direccion2), '')) AS direccion,
       TRIM(x.ciudad) AS ciudad,
       COALESCE(mr.region_estandar, NULLIF(TRIM(x.region), ''), 'Sin región') AS region,
       COALESCE(mp.pais_estandar, TRIM(x.pais), 'Sin país') AS pais,
       TRIM(x.codigo_postal) AS codigo_postal,
       COALESCE(x.limite_credito, 0) AS limite_credito,
       CASE WHEN COALESCE(x.limite_credito, 0) < 10000 THEN 'Bajo'
            WHEN COALESCE(x.limite_credito, 0) < 50000 THEN 'Medio'
            ELSE 'Alto' END AS segmento_credito,
       x.id_empleado_rep_ventas
FROM (SELECT c.*,
             MIN(c.id_cliente) OVER (PARTITION BY UPPER(TRIM(c.nombre_cliente)), TRIM(c.telefono), UPPER(TRIM(c.ciudad))) AS id_canonico
      FROM stg_cliente c) x
LEFT JOIN map_pais   mp ON mp.pais_origen   = TRIM(x.pais)
LEFT JOIN map_region mr ON mr.region_origen = TRIM(x.region);

CREATE TABLE trf_producto AS
SELECT p.id_producto,
       TRIM(p.codigo_producto) AS codigo_producto,
       TRIM(p.nombre) AS nombre,
       p.categoria AS id_categoria,
       TRIM(c.desc_categoria) AS categoria,
       COALESCE(NULLIF(TRIM(p.proveedor), ''), 'Sin proveedor') AS proveedor,
       COALESCE(NULLIF(TRIM(p.dimensiones), ''), 'No definido') AS dimensiones,
       p.cantidad_en_stock,
       p.precio_venta,
       p.precio_proveedor,
       p.precio_venta - p.precio_proveedor AS margen_unitario,
       CASE WHEN p.precio_venta > 0 THEN ROUND((p.precio_venta - p.precio_proveedor) * 100.0 / p.precio_venta, 2) END AS margen_pct,
       CASE WHEN p.precio_venta < 10 THEN 'Economico'
            WHEN p.precio_venta < 50 THEN 'Medio'
            ELSE 'Premium' END AS rango_precio
FROM stg_producto p
JOIN stg_categoria_producto c ON c.id_categoria = p.categoria;

CREATE TABLE trf_pedido AS
SELECT y.id_pedido, y.fecha_pedido, y.fecha_esperada, y.fecha_entrega_ok AS fecha_entrega, y.estado,
       y.id_cliente AS id_cliente_origen, y.id_canonico AS id_cliente_canonico, y.ind_fechas_validas,
       CASE WHEN y.fecha_entrega_ok IS NOT NULL AND y.ind_fechas_validas = 1
            THEN CAST(julianday(y.fecha_entrega_ok) - julianday(y.fecha_esperada) AS INTEGER) END AS dias_retraso
FROM (
  SELECT p.id_pedido, p.fecha_pedido, p.fecha_esperada, TRIM(p.estado) AS estado, p.id_cliente,
         c.id_cliente_canonico AS id_canonico,
         CASE WHEN TRIM(p.estado) = 'Entregado' AND p.fecha_entrega >= p.fecha_pedido THEN p.fecha_entrega END AS fecha_entrega_ok,
         CASE WHEN p.fecha_esperada < p.fecha_pedido THEN 0
              WHEN TRIM(p.estado) = 'Entregado' AND (p.fecha_entrega IS NULL OR p.fecha_entrega < p.fecha_pedido) THEN 0
              ELSE 1 END AS ind_fechas_validas
  FROM stg_pedido p
  JOIN trf_cliente c ON c.id_cliente_origen = p.id_cliente
) y;

CREATE TABLE trf_detalle AS
SELECT d.id_detalle_pedido, d.id_pedido, d.id_producto, d.numero_linea, d.cantidad, d.precio_unidad,
       d.cantidad * d.precio_unidad AS importe_venta,
       d.cantidad * p.precio_proveedor AS costo_total,
       d.cantidad * d.precio_unidad - d.cantidad * p.precio_proveedor AS margen_bruto,
       CASE WHEN d.precio_unidad < 0.5 * p.precio_venta THEN 1 ELSE 0 END AS ind_precio_atipico
FROM (SELECT s.*,
             ROW_NUMBER() OVER (PARTITION BY s.id_pedido, s.id_producto, s.cantidad, s.precio_unidad, s.numero_linea
                                ORDER BY s.id_detalle_pedido) AS rn
      FROM stg_detalle_pedido s) d
JOIN trf_producto p ON p.id_producto = d.id_producto
WHERE d.rn = 1;

CREATE TABLE trf_pago AS
SELECT p.id_pago, p.id_cliente AS id_cliente_origen, c.id_cliente_canonico,
       TRIM(p.forma_pago) AS forma_pago, TRIM(p.id_transaccion) AS id_transaccion, p.fecha_pago, p.total
FROM stg_pago p
JOIN trf_cliente c ON c.id_cliente_origen = p.id_cliente;

/* Limpieza de caracteres corruptos (mojibake) y de escapes sobrantes */
UPDATE trf_cliente SET
  nombre_cliente  = REPLACE(REPLACE(REPLACE(REPLACE(nombre_cliente,  'Ã§','ç'),'Ã¨','è'),'Âª','ª'),'Ã“','Ó'),
  nombre_contacto = REPLACE(REPLACE(REPLACE(REPLACE(nombre_contacto, 'Ã§','ç'),'Ã¨','è'),'Âª','ª'),'Ã“','Ó'),
  direccion       = REPLACE(REPLACE(REPLACE(REPLACE(direccion,       'Ã§','ç'),'Ã¨','è'),'Âª','ª'),'Ã“','Ó'),
  ciudad          = REPLACE(REPLACE(REPLACE(REPLACE(ciudad,          'Ã§','ç'),'Ã¨','è'),'Âª','ª'),'Ã“','Ó');
UPDATE trf_producto SET
  nombre    = REPLACE(REPLACE(REPLACE(REPLACE(nombre,    'Ã§','ç'),'Ã¨','è'),'Âª','ª'),'Ã“','Ó'),
  proveedor = REPLACE(REPLACE(REPLACE(REPLACE(proveedor, 'Ã§','ç'),'Ã¨','è'),'Âª','ª'),'Ã“','Ó');
UPDATE trf_producto SET nombre = REPLACE(nombre, '\"', '"');
