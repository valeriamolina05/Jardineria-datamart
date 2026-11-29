/* =====================================================================
   Correccion 01 (version SQLite, la que ejecuta ejecutar_pruebas_calidad.py)
   Anomalia: numero_linea repetido o con huecos dentro de un mismo pedido
   (hallazgo de las pruebas ORI-UN-08, DM-UN-06/07, STG-DQ-17 y E2-S-33).
   Patron observado: 19 lineas del producto 87 (Cerezo, 10 x 70, detalles 300 a 318)
   traen numero_linea = 1 aunque varios de esos pedidos ya tenian una linea 1;
   ademas el pedido 11 salta de la linea 1 a la 3 y los pedidos 9 y 48 repiten numeros.
   Regla: renumerar 1..n por pedido conservando el orden relativo
   (numero_linea original, luego id_detalle_pedido). No cambia importes,
   cantidades ni totales; solo restablece la clave natural (pedido, linea).
   ===================================================================== */
-- Capa transformada de EA3
UPDATE trf_detalle SET numero_linea = (
  SELECT r.nl FROM (SELECT id_detalle_pedido AS id,
                           ROW_NUMBER() OVER (PARTITION BY id_pedido ORDER BY numero_linea, id_detalle_pedido) AS nl
                    FROM trf_detalle) r
  WHERE r.id = trf_detalle.id_detalle_pedido);

-- Data mart de EA3
UPDATE fact_ventas SET numero_linea = (
  SELECT r.nl FROM (SELECT id_detalle_pedido AS id,
                           ROW_NUMBER() OVER (PARTITION BY id_pedido ORDER BY numero_linea, id_detalle_pedido) AS nl
                    FROM fact_ventas) r
  WHERE r.id = fact_ventas.id_detalle_pedido);
