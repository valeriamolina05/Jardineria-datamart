-- ============================================================
-- BK (BACKUP) DE LAS BASES DE DATOS jardineria Y Staging
-- Ajuste la ruta @ruta a una carpeta existente con permisos de escritura
-- para la cuenta del servicio de SQL Server.
-- ============================================================
USE master;
GO
BACKUP DATABASE jardineria TO DISK = N'C:\BK\jardineria.bak'
  WITH FORMAT, INIT, NAME = N'jardineria-completo', CHECKSUM, STATS = 10;
GO
BACKUP DATABASE Staging TO DISK = N'C:\BK\Staging.bak'
  WITH FORMAT, INIT, NAME = N'Staging-completo', CHECKSUM, STATS = 10;
GO
-- Verificacion de los respaldos
RESTORE VERIFYONLY FROM DISK = N'C:\BK\jardineria.bak' WITH CHECKSUM;
RESTORE VERIFYONLY FROM DISK = N'C:\BK\Staging.bak' WITH CHECKSUM;
GO
