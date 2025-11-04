-------------------------------------------------------------
-- Stored Procedure: DBA.dbo.sp_MonitorCPU_History
-- Autor: Mário Velloso
-- Descrição:
--   Coleta histórico de uso de CPU (SQL Server x Sistema)
--   e mantém os últimos 7 dias registrados em tabela persistente.
--
-- Modo de uso:
--   EXEC DBA.dbo.sp_MonitorCPU_History;
--
-- Observação:
--   - A tabela [DBA].[dbo].[CPU_History] será criada automaticamente.
--   - Execute o script no banco [master] apenas na primeira vez.
-------------------------------------------------------------
USE master;
GO

-- Garante que o banco DBA exista
IF DB_ID('DBA') IS NULL
BEGIN
    PRINT 'Creating database [DBA]...';
    CREATE DATABASE DBA;
END
GO

-- Usa o banco DBA
USE DBA;
GO

-- Cria tabela de histórico (se ainda não existir)
IF OBJECT_ID('dbo.CPU_History', 'U') IS NULL
BEGIN
    PRINT 'Creating table [DBA].[dbo].[CPU_History]...';
    CREATE TABLE dbo.CPU_History
    (
        RecordID INT IDENTITY(1,1) PRIMARY KEY,
        EventTime DATETIME NOT NULL,
        SQLCPU TINYINT NOT NULL,
        SystemIdle TINYINT NOT NULL,
        OtherCPU TINYINT NOT NULL,
        CaptureTime DATETIME NOT NULL DEFAULT GETDATE()
    );
END
GO

-- Remove procedure antiga (se houver)
IF OBJECT_ID('dbo.sp_MonitorCPU_History', 'P') IS NOT NULL
    DROP PROCEDURE dbo.sp_MonitorCPU_History;
GO

-------------------------------------------------------------
-- Criação da procedure
-------------------------------------------------------------
CREATE PROCEDURE dbo.sp_MonitorCPU_History
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @gc VARCHAR(MAX), @gi VARCHAR(MAX);

    -------------------------------------------------------------
    -- 1️ Coleta dados atuais do ring buffer
    -------------------------------------------------------------
    WITH BR_Data AS (
        SELECT timestamp, CONVERT(XML, record) AS record
        FROM sys.dm_os_ring_buffers
        WHERE ring_buffer_type = N'RING_BUFFER_SCHEDULER_MONITOR'
          AND record LIKE '%<SystemHealth>%'
    ),
    Extracted_XML AS (
        SELECT 
            timestamp,
            record.value('(./Record/@id)[1]', 'int') AS record_id,
            record.value('(./Record/SchedulerMonitorEvent/SystemHealth/SystemIdle)[1]', 'bigint') AS SystemIdle,
            record.value('(./Record/SchedulerMonitorEvent/SystemHealth/ProcessUtilization)[1]', 'bigint') AS SQLCPU
        FROM BR_Data
    )
    SELECT 
        record_id,
        ROW_NUMBER() OVER (ORDER BY record_id) AS rn,
        DATEADD(ms, -1 * ((SELECT ms_ticks FROM sys.dm_os_sys_info) - [timestamp]), GETDATE()) AS EventTime,
        SQLCPU,
        SystemIdle,
        100 - SystemIdle - SQLCPU AS OtherCPU
    INTO #CPU_Data
    FROM Extracted_XML;

    -------------------------------------------------------------
    -- 2️ Insere no histórico (mantém últimos 7 dias)
    -------------------------------------------------------------
    INSERT INTO DBA.dbo.CPU_History (EventTime, SQLCPU, SystemIdle, OtherCPU)
    SELECT EventTime, SQLCPU, SystemIdle, OtherCPU
    FROM #CPU_Data;

    DELETE FROM DBA.dbo.CPU_History
    WHERE EventTime < DATEADD(DAY, -7, GETDATE());

    -------------------------------------------------------------
    -- 3️ Monta gráfico (aba Spatial Results)
    -------------------------------------------------------------
    SELECT 
        @gc = CAST((
            SELECT CAST(d1.rn AS VARCHAR) + ' ' + CAST(d1.SQLCPU AS VARCHAR) + ','
            FROM #CPU_Data AS d1
            ORDER BY d1.rn
            FOR XML PATH('')
        ) AS VARCHAR(MAX)),
        @gi = CAST((
            SELECT CAST(d1.rn AS VARCHAR) + ' ' + CAST(d1.OtherCPU AS VARCHAR) + ','
            FROM #CPU_Data AS d1
            ORDER BY d1.rn
            FOR XML PATH('')
        ) AS VARCHAR(MAX))
    OPTION (RECOMPILE);

    SELECT 
        CAST('LINESTRING(' + LEFT(@gc, LEN(@gc) - 1) + ')' AS GEOMETRY) AS GeometryData,
        'SQL Server CPU %' AS Measure
    UNION ALL
    SELECT 
        CAST('LINESTRING(1 100,2 100)' AS GEOMETRY),
        ''
    UNION ALL
    SELECT 
        CAST('LINESTRING(' + LEFT(@gi, LEN(@gi) - 1) + ')' AS GEOMETRY),
        'Other Processes CPU %';

    -------------------------------------------------------------
    -- 4️ Mostra os últimos registros coletados (opcional)
    -------------------------------------------------------------
    SELECT TOP 100
        EventTime,
        SQLCPU AS [SQL CPU %],
        SystemIdle AS [Idle %],
        OtherCPU AS [Other Processes %]
    FROM DBA.dbo.CPU_History
    ORDER BY EventTime DESC;

    DROP TABLE #CPU_Data;
END
GO
