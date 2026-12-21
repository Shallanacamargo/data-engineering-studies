# Installing SQL Server and SSMS on Windows

How I set up my study environment in December 2026. Everything is free.

## 1. SQL Server 2025 Enterprise Developer

The **Developer** edition is free for development and testing (not for production). It has all the Enterprise features.

`winget install --id Microsoft.SQLServer.2022.Developer` failed with error `3762504530`, so I used the installer from the Microsoft website:

1. Page: https://www.microsoft.com/sql-server/sql-server-downloads
2. Under **SQL Server 2025 Developer**, click **Download Enterprise Developer edition**.
   (Not Express, which is more limited, and not the evaluation version.)
3. If the browser does not save the file, download it with PowerShell:

   ```powershell
   Invoke-WebRequest -UseBasicParsing -Uri "https://go.microsoft.com/fwlink/?linkid=2344711&clcid=0x409&culture=en-us&country=us" -OutFile "$HOME\sqlserver.exe"
   ```

4. Run it as administrator:

   ```powershell
   Start-Process "$HOME\sqlserver.exe" -Verb RunAs
   ```

5. Choose **Basic**, accept the licence and click **Install**.
6. At the end it shows **Installation has completed successfully**, with:
   - Instance name: `MSSQLSERVER` (default instance)
   - Connection: `Server=localhost;Database=master;Trusted_Connection=True;`
   - Version: 17.0.1000.7 (SQL Server 2025)

To check that the service is running:

```powershell
Get-Service MSSQLSERVER
```

It should show **Running**.

## 2. SSMS (SQL Server Management Studio)

The program where you write and run SQL.

1. In the installer's final window, click **Install SSMS**, or download it from
   https://learn.microsoft.com/sql/ssms/install/install
2. In the Visual Studio Installer, keep only the essentials (**SSMS Core Components**).
   I unchecked *Hybrid and Migration*, which is for migrating to Azure.
3. Click **Install**. Installed version: SSMS 22.

## 3. First connection

In SSMS, in the **Connect** window:

| Field | Value |
| --- | --- |
| Server name | `localhost` |
| Authentication | Windows Authentication |
| Trust server certificate | checked (without it you get a certificate error) |

Then: **New Query** (or **Ctrl + N**), write the SQL and press **F5**.

## 4. Create the database

```sql
CREATE DATABASE bpstat;
```

The rest (`gold` schema, tables and CSV load) is in `00_setup.sql`.

## Useful SSMS shortcuts

| Shortcut | What it does |
| --- | --- |
| F5 | Runs everything (or only the selection) |
| Ctrl + N | New query |
| Ctrl + R | Shows / hides the results |
| Ctrl + K, Ctrl + C | Comments out the selected lines |
| Ctrl + K, Ctrl + U | Uncomments them |
| Ctrl + L | Shows the estimated execution plan |
