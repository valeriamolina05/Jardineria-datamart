/* Correccion 01 aplicada a Staging de EA2 (stg_detalle_pedido no tiene id de detalle:
   la clave es (id_pedido, id_producto), por eso se desempata por id_producto). */
UPDATE stg.stg_detalle_pedido SET numero_linea = (
  SELECT r.nl FROM (SELECT id_pedido AS p, id_producto AS pr,
                           ROW_NUMBER() OVER (PARTITION BY id_pedido ORDER BY numero_linea, id_producto) AS nl
                    FROM stg.stg_detalle_pedido) r
  WHERE r.p = stg.stg_detalle_pedido.id_pedido AND r.pr = stg.stg_detalle_pedido.id_producto);
