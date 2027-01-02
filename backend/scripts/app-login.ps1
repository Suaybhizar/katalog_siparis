<#
.SYNOPSIS
  API'nin veritabanı hesabını en az yetkiyle tanımlar.
.DESCRIPTION
  Hesap veriyi okur ve yazar; tablo oluşturamaz, denetim kaydını ve migration geçmişini silemez.
  Şemayı yönetici hesabıyla "KatalogSiparis.Api migrate" günceller; önce o, sonra bu betik çalıştırılır.
  Yeniden çalıştırılabilir. Betiği çalıştıran kişi SQL Server yöneticisi olmalıdır.
.EXAMPLE
  pwsh backend/scripts/app-login.ps1 -Server .\SQLEXPRESS -Login 'NT AUTHORITY\LOCAL SERVICE'
#>
param(
    [Parameter(Mandatory)] [string]$Server,
    [string]$Database = 'KatalogSiparis',
    [Parameter(Mandatory)] [string]$Login
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Format-Name([string]$Name) { '[' + $Name.Replace(']', ']]') + ']' }

$connection = [System.Data.SqlClient.SqlConnection]::new("Server=$Server;Database=master;Integrated Security=True;TrustServerCertificate=True")
try {
    $connection.Open()
    $connection.ChangeDatabase($Database)

    function Invoke-Sql([string]$Sql) {
        $command = $connection.CreateCommand()
        $command.CommandText = $Sql
        [void]$command.Parameters.AddWithValue('@login', $Login)
        return $command.ExecuteScalar()
    }

    $name = Format-Name $Login
    if ((Invoke-Sql 'SELECT SUSER_ID(@login)') -is [DBNull]) { [void](Invoke-Sql "CREATE LOGIN $name FROM WINDOWS") }
    if ((Invoke-Sql "SELECT IS_SRVROLEMEMBER(N'sysadmin', @login)") -eq 1) {
        throw "$Login SQL Server yöneticisi; sınırlama işe yaramaz. API için ayrı bir Windows hesabı kullanın."
    }
    if ((Invoke-Sql "SELECT USER_ID(N'katalog_api')") -is [DBNull]) { [void](Invoke-Sql "CREATE USER [katalog_api] FOR LOGIN $name") }
    foreach ($sql in @(
            'ALTER ROLE [db_datareader] ADD MEMBER [katalog_api]'
            'ALTER ROLE [db_datawriter] ADD MEMBER [katalog_api]'
            'DENY DELETE ON [dbo].[AuditLogs] TO [katalog_api]'
            'DENY INSERT, UPDATE, DELETE ON [dbo].[__EFMigrationsHistory] TO [katalog_api]'
        )) { [void](Invoke-Sql $sql) }
    Write-Output "Hazır: $Login, $Database veritabanında yalnızca okur ve yazar."
}
finally { $connection.Dispose() }
