-- ADM20: conserva el motivo indicado al anular una factura.
USE [PrograV_Factura];
GO

IF COL_LENGTH('finanzas.Factura', 'MotivoAnulacion') IS NULL
    ALTER TABLE finanzas.Factura
    ADD MotivoAnulacion nvarchar(500) NULL;
GO
