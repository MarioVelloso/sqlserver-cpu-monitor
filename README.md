# SQL Server CPU Monitor

Automatiza o monitoramento de CPU no SQL Server usando uma Stored Procedure e SQL Agent Job.

## Scripts

- `sp/monitor_cpu.sql` → Cria a stored procedure para monitorar CPU.
- `jobs/create_job_monitor_cpu.sql` → Cria o SQL Agent Job para executar a SP periodicamente.

## Como usar

1. Execute o script da SP no seu banco de dados.
2. Execute o script do Job para agendar a execução.
3. Confira os logs ou alertas para monitorar a CPU.

## Exemplo de resultado

| DataHora            | CPU_Usage |
|--------------------|-----------|
| 2025-11-04 08:00:00 | 23%       |

## Observações

- Scripts testados no SQL Server 2019.
- Personalize o Job conforme sua necessidade.
