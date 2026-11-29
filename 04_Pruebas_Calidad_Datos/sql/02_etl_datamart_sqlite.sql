/* =====================================================================
   02_etl_datamart_sqlite.sql
   Reconstruccion en SQLite de la etapa 3 del ETL de EA3
   (05_Crear_DataMart.sql + 06_Carga_DataMart.sql): dimensiones, hechos y
   claves sustitutas. En SQLite el data mart vive en el mismo archivo que
   staging (los nombres dim_* / fact_* no colisionan con stg_* / trf_*).
   Las llaves foraneas se declaran y el runner activa PRAGMA foreign_keys,
   de modo que cualquier huerfano haria fallar la carga.
   ===================================================================== */
CREATE TABLE dim_tiempo (
  sk_tiempo INTEGER PRIMARY KEY, fecha DATE, anio INT NOT NULL, trimestre INT NOT NULL, mes INT NOT NULL,
  nombre_mes TEXT NOT NULL, anio_mes INT NOT NULL, dia INT NOT NULL, dia_semana INT NOT NULL,
  nombre_dia TEXT NOT NULL, es_fin_semana INT NOT NULL);

CREATE TABLE dim_cliente (
  sk_cliente INTEGER PRIMARY KEY AUTOINCREMENT, id_cliente_origen INT NOT NULL UNIQUE,
  nombre_cliente TEXT NOT NULL, nombre_contacto TEXT NOT NULL, telefono TEXT, direccion TEXT,
  ciudad TEXT NOT NULL, region TEXT NOT NULL, pais TEXT NOT NULL, codigo_postal TEXT,
  limite_credito NUMERIC NOT NULL, segmento_credito TEXT NOT NULL);

CREATE TABLE dim_producto (
  sk_producto INTEGER PRIMARY KEY AUTOINCREMENT, id_producto_origen INT NOT NULL UNIQUE,
  codigo_producto TEXT NOT NULL, nombre TEXT NOT NULL, categoria TEXT NOT NULL, proveedor TEXT NOT NULL,
  dimensiones TEXT NOT NULL, cantidad_en_stock INT NOT NULL, precio_venta_lista NUMERIC NOT NULL,
  precio_proveedor NUMERIC, margen_unitario_lista NUMERIC, margen_pct_lista NUMERIC, rango_precio TEXT NOT NULL);

CREATE TABLE dim_empleado (
  sk_empleado INTEGER PRIMARY KEY AUTOINCREMENT, id_empleado_origen INT NOT NULL UNIQUE,
  nombre_completo TEXT NOT NULL, puesto TEXT NOT NULL, email TEXT, extension TEXT, nombre_jefe TEXT NOT NULL,
  codigo_oficina TEXT NOT NULL, ciudad_oficina TEXT NOT NULL, pais_oficina TEXT NOT NULL, region_oficina TEXT NOT NULL);

CREATE TABLE dim_estado_pedido (
  sk_estado_pedido INTEGER PRIMARY KEY AUTOINCREMENT, estado TEXT NOT NULL UNIQUE, es_venta_efectiva INT NOT NULL);

CREATE TABLE fact_ventas (
  sk_venta INTEGER PRIMARY KEY AUTOINCREMENT,
  sk_tiempo_pedido INT NOT NULL REFERENCES dim_tiempo(sk_tiempo),
  sk_tiempo_entrega INT NOT NULL REFERENCES dim_tiempo(sk_tiempo),
  sk_cliente INT NOT NULL REFERENCES dim_cliente(sk_cliente),
  sk_producto INT NOT NULL REFERENCES dim_producto(sk_producto),
  sk_empleado INT NOT NULL REFERENCES dim_empleado(sk_empleado),
  sk_estado_pedido INT NOT NULL REFERENCES dim_estado_pedido(sk_estado_pedido),
  id_pedido INT NOT NULL, id_detalle_pedido INT NOT NULL, numero_linea INT NOT NULL, cantidad INT NOT NULL,
  precio_unidad NUMERIC NOT NULL, importe_venta NUMERIC NOT NULL, costo_total NUMERIC, margen_bruto NUMERIC,
  dias_retraso_entrega INT, ind_fechas_validas INT NOT NULL, ind_precio_atipico INT NOT NULL);

CREATE TABLE fact_pagos (
  sk_pago INTEGER PRIMARY KEY AUTOINCREMENT,
  sk_tiempo_pago INT NOT NULL REFERENCES dim_tiempo(sk_tiempo),
  sk_cliente INT NOT NULL REFERENCES dim_cliente(sk_cliente),
  id_pago_origen INT NOT NULL UNIQUE, id_transaccion TEXT NOT NULL, forma_pago TEXT NOT NULL, total_pago NUMERIC NOT NULL);

/* ---------- dim_tiempo: calendario 2006-2009 + miembro -1 ---------- */
INSERT INTO dim_tiempo VALUES (-1, NULL, 0, 0, 0, 'Sin fecha', 0, 0, 0, 'Sin fecha', 0);

WITH RECURSIVE fechas(fecha) AS (
  SELECT date('2006-01-01') UNION ALL SELECT date(fecha, '+1 day') FROM fechas WHERE fecha < '2009-12-31'
), f AS (
  SELECT fecha,
         CAST(strftime('%Y', fecha) AS INT) AS y, CAST(strftime('%m', fecha) AS INT) AS m,
         CAST(strftime('%d', fecha) AS INT) AS d,
         (CAST(julianday(fecha) - julianday('1900-01-01') AS INT) % 7) + 1 AS dow   -- 1900-01-01 fue lunes
  FROM fechas)
INSERT INTO dim_tiempo
SELECT y*10000 + m*100 + d, fecha, y, (m + 2) / 3, m,
       CASE m WHEN 1 THEN 'Enero' WHEN 2 THEN 'Febrero' WHEN 3 THEN 'Marzo' WHEN 4 THEN 'Abril' WHEN 5 THEN 'Mayo'
              WHEN 6 THEN 'Junio' WHEN 7 THEN 'Julio' WHEN 8 THEN 'Agosto' WHEN 9 THEN 'Septiembre'
              WHEN 10 THEN 'Octubre' WHEN 11 THEN 'Noviembre' ELSE 'Diciembre' END,
       y*100 + m, d, dow,
       CASE dow WHEN 1 THEN 'Lunes' WHEN 2 THEN 'Martes' WHEN 3 THEN 'Miercoles' WHEN 4 THEN 'Jueves'
                WHEN 5 THEN 'Viernes' WHEN 6 THEN 'Sabado' ELSE 'Domingo' END,
       CASE WHEN dow >= 6 THEN 1 ELSE 0 END
FROM f;

INSERT INTO dim_cliente (id_cliente_origen, nombre_cliente, nombre_contacto, telefono, direccion, ciudad, region, pais,
                         codigo_postal, limite_credito, segmento_credito)
SELECT id_cliente_origen, nombre_cliente, nombre_contacto, telefono, direccion, ciudad, region, pais,
       codigo_postal, limite_credito, segmento_credito
FROM trf_cliente WHERE ind_duplicado = 0 ORDER BY id_cliente_origen;

INSERT INTO dim_producto (id_producto_origen, codigo_producto, nombre, categoria, proveedor, dimensiones, cantidad_en_stock,
                          precio_venta_lista, precio_proveedor, margen_unitario_lista, margen_pct_lista, rango_precio)
SELECT id_producto, codigo_producto, nombre, categoria, proveedor, dimensiones, cantidad_en_stock,
       precio_venta, precio_proveedor, margen_unitario, margen_pct, rango_precio
FROM trf_producto ORDER BY id_producto;

INSERT INTO dim_empleado (id_empleado_origen, nombre_completo, puesto, email, extension, nombre_jefe,
                          codigo_oficina, ciudad_oficina, pais_oficina, region_oficina)
SELECT id_empleado, nombre_completo, puesto, email, extension, nombre_jefe,
       codigo_oficina, ciudad_oficina, pais_oficina, region_oficina
FROM trf_empleado ORDER BY id_empleado;

INSERT INTO dim_estado_pedido (estado, es_venta_efectiva)
SELECT DISTINCT estado, CASE WHEN estado = 'Rechazado' THEN 0 ELSE 1 END FROM trf_pedido;

INSERT INTO fact_ventas (sk_tiempo_pedido, sk_tiempo_entrega, sk_cliente, sk_producto, sk_empleado, sk_estado_pedido,
       id_pedido, id_detalle_pedido, numero_linea, cantidad, precio_unidad, importe_venta, costo_total, margen_bruto,
       dias_retraso_entrega, ind_fechas_validas, ind_precio_atipico)
SELECT tp.sk_tiempo, COALESCE(te.sk_tiempo, -1), dc.sk_cliente, dp.sk_producto, de.sk_empleado, es.sk_estado_pedido,
       d.id_pedido, d.id_detalle_pedido, d.numero_linea, d.cantidad, d.precio_unidad, d.importe_venta,
       d.costo_total, d.margen_bruto, o.dias_retraso, o.ind_fechas_validas, d.ind_precio_atipico
FROM trf_detalle d
JOIN trf_pedido  o  ON o.id_pedido = d.id_pedido
JOIN trf_cliente c  ON c.id_cliente_origen = o.id_cliente_canonico
JOIN dim_tiempo        tp ON tp.fecha = o.fecha_pedido
LEFT JOIN dim_tiempo   te ON te.fecha = o.fecha_entrega
JOIN dim_cliente       dc ON dc.id_cliente_origen = o.id_cliente_canonico
JOIN dim_producto      dp ON dp.id_producto_origen = d.id_producto
JOIN dim_empleado      de ON de.id_empleado_origen = c.id_empleado_rep_ventas
JOIN dim_estado_pedido es ON es.estado = o.estado
ORDER BY d.id_detalle_pedido;

INSERT INTO fact_pagos (sk_tiempo_pago, sk_cliente, id_pago_origen, id_transaccion, forma_pago, total_pago)
SELECT tp.sk_tiempo, dc.sk_cliente, p.id_pago, p.id_transaccion, p.forma_pago, p.total
FROM trf_pago p
JOIN dim_tiempo  tp ON tp.fecha = p.fecha_pago
JOIN dim_cliente dc ON dc.id_cliente_origen = p.id_cliente_canonico
ORDER BY p.id_pago;
