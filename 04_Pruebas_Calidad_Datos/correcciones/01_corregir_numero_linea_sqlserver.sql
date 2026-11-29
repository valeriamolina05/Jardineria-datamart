/* =====================================================================
   Correccion 01 (version SQL Server / T-SQL)
   Misma regla que 01_corregir_numero_linea_sqlite.sql: renumerar numero_linea
   1..n por pedido, conservando el orden relativo.
   Ejecutar DESPUES de 03_EA3_ETL_DataMart/scripts/06_Carga_DataMart.sql.
   Es re-ejecutable (solo toca las filas cuyo numero cambia).
   NOTA: esta version no se pudo ejecutar en el entorno donde se armo el
   repositorio (sin SQL Server); su logica equivale a la version SQLite, que
   si se ejecuto y paso las pruebas. Probarla en SSMS antes de entregarla.
   ===================================================================== */
USE Staging_Jardineria;
GO
;WITH r AS (
    SELECT id_detalle_pedido,
           ROW_NUMBER() OVER (PARTITION BY id_pedido ORDER BY numero_linea, id_detalle_pedido) AS nl
    FROM dbo.trf_detalle
)
UPDATE d SET numero_linea = r.nl
FROM dbo.trf_detalle d JOIN r ON r.id_detalle_pedido = d.id_detalle_pedido
WHERE d.numero_linea <> r.nl;
GO

USE DM_Jardineria;
GO
;WITH r AS (
    SELECT id_detalle_pedido,
           ROW_NUMBER() OVER (PARTITION BY id_pedido ORDER BY numero_linea, id_detalle_pedido) AS nl
    FROM dbo.fact_ventas
)
UPDATE f SET numero_linea = r.nl
FROM dbo.fact_ventas f JOIN r ON r.id_detalle_pedido = f.id_detalle_pedido
WHERE f.numero_linea <> r.nl;
GO

-- Verificacion: debe devolver 0 filas
SELECT id_pedido, numero_linea, COUNT(*) AS filas
FROM dbo.fact_ventas GROUP BY id_pedido, numero_linea HAVING COUNT(*) > 1;
GO
