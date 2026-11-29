/* =====================================================================
   09_Backup_Bases.sql
   Respaldo (BK) de las tres bases de datos trabajadas en el proyecto.
   Ejecutar en SQL Server despues de completar el ETL.
   AJUSTE la carpeta @ruta a una ruta existente y con permisos de escritura
   para la cuenta del servicio de SQL Server.
   ===================================================================== */
USE master;
GO

DECLARE @ruta NVARCHAR(260) = N'C:\Backup\Jardineria\';

DECLARE @sql NVARCHAR(MAX) = N'
BACKUP DATABASE jardineria         TO DISK = ''' + @ruta + N'jardineria.bak''         WITH INIT, FORMAT, STATS = 10, NAME = N''BK jardineria (origen)'';
BACKUP DATABASE Staging_Jardineria TO DISK = ''' + @ruta + N'Staging_Jardineria.bak'' WITH INIT, FORMAT, STATS = 10, NAME = N''BK Staging_Jardineria'';
BACKUP DATABASE DM_Jardineria      TO DISK = ''' + @ruta + N'DM_Jardineria.bak''      WITH INIT, FORMAT, STATS = 10, NAME = N''BK DM_Jardineria (data mart)'';';
EXEC sp_executesql @sql;
GO

/* Verificacion de los respaldos generados
RESTORE VERIFYONLY FROM DISK = N'C:\Backup\Jardineria\jardineria.bak';
RESTORE VERIFYONLY FROM DISK = N'C:\Backup\Jardineria\Staging_Jardineria.bak';
RESTORE VERIFYONLY FROM DISK = N'C:\Backup\Jardineria\DM_Jardineria.bak';

Restauracion (en otro servidor):
RESTORE DATABASE DM_Jardineria FROM DISK = N'C:\Backup\Jardineria\DM_Jardineria.bak' WITH REPLACE;
*/
