# Instalar o SQL Server e o SSMS no Windows

Como instalei o ambiente de estudo, em dezembro de 2026. Tudo é gratuito.

## 1. SQL Server 2025 Enterprise Developer

A edição **Developer** é gratuita para desenvolvimento e testes (não pode ser usada em produção). Tem todas as funcionalidades da Enterprise.

O `winget install --id Microsoft.SQLServer.2022.Developer` falhou com o erro `3762504530`, por isso usei o instalador do site da Microsoft:

1. Página: https://www.microsoft.com/sql-server/sql-server-downloads
2. Em **SQL Server 2025 Developer**, clicar em **Download Enterprise Developer edition**.
   (Não escolher Express, que é mais limitada, nem a versão de avaliação.)
3. Se o navegador não guardar o ficheiro, descarregar pelo PowerShell:

   ```powershell
   Invoke-WebRequest -UseBasicParsing -Uri "https://go.microsoft.com/fwlink/?linkid=2344711&clcid=0x409&culture=en-us&country=us" -OutFile "$HOME\sqlserver.exe"
   ```

4. Abrir como administrador:

   ```powershell
   Start-Process "$HOME\sqlserver.exe" -Verb RunAs
   ```

5. Escolher **Basic**, aceitar a licença e clicar em **Install**.
6. No fim aparece **Installation has completed successfully**, com:
   - Instance name: `MSSQLSERVER` (instância por omissão)
   - Ligação: `Server=localhost;Database=master;Trusted_Connection=True;`
   - Versão: 17.0.1000.7 (SQL Server 2025)

Para confirmar que o serviço está a correr:

```powershell
Get-Service MSSQLSERVER
```

Deve mostrar **Running**.

## 2. SSMS (SQL Server Management Studio)

É o programa onde se escreve e corre o SQL.

1. Na janela final do instalador, clicar em **Install SSMS**, ou descarregar em
   https://learn.microsoft.com/sql/ssms/install/install
2. No Visual Studio Installer, deixar só o essencial (**SSMS Core Components**).
   Desmarquei *Hybrid and Migration*, que serve para migrar para o Azure.
3. Clicar em **Install**. Versão instalada: SSMS 22.

## 3. Primeira ligação

No SSMS, na janela **Connect**:

| Campo | Valor |
| --- | --- |
| Server name | `localhost` |
| Authentication | Windows Authentication |
| Trust server certificate | marcado (sem isto dá erro de certificado) |

Depois: **New Query** (ou **Ctrl + N**), escrever o SQL e carregar em **F5**.

## 4. Criar a base

```sql
CREATE DATABASE bpstat;
```

O resto (esquema `gold`, tabelas e carga dos CSV) está em `00_preparacao.sql`.

## Atalhos úteis no SSMS

| Atalho | O que faz |
| --- | --- |
| F5 | Corre tudo (ou só o que estiver selecionado) |
| Ctrl + N | Nova consulta |
| Ctrl + R | Mostra / esconde os resultados |
| Ctrl + K, Ctrl + C | Comenta as linhas selecionadas |
| Ctrl + K, Ctrl + U | Tira o comentário |
| Ctrl + L | Mostra o plano de execução estimado |
