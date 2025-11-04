USE msdb;
GO

-------------------------------------------------------------
-- 1️ Remove job antigo (se já existir)
-------------------------------------------------------------
IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = N'Monitor_CPU_History')
BEGIN
    EXEC msdb.dbo.sp_delete_job @job_name = N'Monitor_CPU_History';
    PRINT 'Old job "Monitor_CPU_History" removed.';
END
GO

-------------------------------------------------------------
-- 2️ Cria o novo Job
-------------------------------------------------------------
DECLARE @jobId UNIQUEIDENTIFIER;
DECLARE @schedule_id INT;  -- variável adicionada para evitar o erro

EXEC msdb.dbo.sp_add_job
    @job_name = N'Monitor_CPU_History',
    @enabled = 1,
    @notify_level_eventlog = 0,
    @notify_level_email = 0,
    @notify_level_netsend = 0,
    @notify_level_page = 0,
    @delete_level = 0,
    @description = N'Captura e registra o uso de CPU (SQL Server, Sistema e Outros Processos) a cada 15 minutos no banco DBA.',
    @category_name = N'[Uncategorized (Local)]',
    @owner_login_name = N'sa',
    @job_id = @jobId OUTPUT;
PRINT 'Job "Monitor_CPU_History" created.';

-------------------------------------------------------------
-- 3️ Adiciona o Step de execução da procedure
-------------------------------------------------------------
EXEC msdb.dbo.sp_add_jobstep
    @job_id = @jobId,
    @step_name = N'Capturar_CPU',
    @subsystem = N'TSQL',
    @command = N'EXEC DBA.dbo.sp_MonitorCPU_History;',
    @retry_attempts = 3,
    @retry_interval = 5,
    @database_name = N'DBA',
    @output_file_name = N'C:\Logs\Monitor_CPU_History.log';
PRINT 'Step added.';

-------------------------------------------------------------
-- 4️ Define o agendamento (a cada 15 minutos)
-------------------------------------------------------------
EXEC msdb.dbo.sp_add_schedule
    @schedule_name = N'Every_15_Minutes',
    @enabled = 1,
    @freq_type = 4,           -- 4 = Daily
    @freq_interval = 1,       -- every day
    @freq_subday_type = 4,    -- 4 = minutes
    @freq_subday_interval = 15,  -- every 15 minutes
    @active_start_time = 0,   -- start at midnight
    @schedule_id = @schedule_id OUTPUT;  -- agora a variável existe

EXEC msdb.dbo.sp_attach_schedule
    @job_id = @jobId,
    @schedule_name = N'Every_15_Minutes';
PRINT 'Schedule attached.';

-------------------------------------------------------------
-- 5️ Anexa o Job ao servidor local
-------------------------------------------------------------
EXEC msdb.dbo.sp_add_jobserver
    @job_id = @jobId,
    @server_name = N'(LOCAL)';
PRINT 'Job attached to local server.';

PRINT 'Job "Monitor_CPU_History" configured successfully.';
GO
