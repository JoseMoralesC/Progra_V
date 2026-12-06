-- ADM21: conserva el motivo indicado al reversar un pago.
USE [PrograV_Pago];
GO

IF COL_LENGTH('finanzas.Pago', 'MotivoReversion') IS NULL
    ALTER TABLE finanzas.Pago
    ADD MotivoReversion nvarchar(500) NULL;
GO
