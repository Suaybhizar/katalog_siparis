<#
.SYNOPSIS
  Veritabanını ve ürün görsellerini yedekler, yedeği doğrular, eskileri siler.
.DESCRIPTION
  Yedek kişisel veri içerir: klasörü yalnızca yetkili kullanıcılara açın ve bir kopyasını başka bir cihazda tutun.
  Klasöre SQL Server hizmet hesabı yazabilmeli. Görev Zamanlayıcı ile her gün çalıştırın (docs/DEPLOYMENT.md).
  Anonimleştirilen müşteri eski yedeklerde kalır; -KeepDays bu süreyi sınırlar (docs/SECURITY.md).
.EXAMPLE
  pwsh backend/scripts/backup.ps1 -Server SUAYB -Folder D:\Yedek -ImageFolder D:\katalog\storage
#>
param(
    [Parameter(Mandatory)] [string]$Server,
    [string]$Database = 'KatalogSiparis',
    [Parameter(Mandatory)] [string]$Folder,
    [string]$ImageFolder,
    [ValidateRange(1, 3650)] [int]$KeepDays = 30
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Invoke-Sql([string]$Sql, [hashtable]$Parameters = @{}) {
    $connection = [System.Data.SqlClient.SqlConnection]::new("Server=$Server;Database=master;Integrated Security=True;TrustServerCertificate=True")
    try {
        $connection.Open()
        $command = $connection.CreateCommand()
        $command.CommandText = $Sql
        $command.CommandTimeout = 0
        foreach ($key in $Parameters.Keys) { [void]$command.Parameters.AddWithValue("@$key", $Parameters[$key]) }
        $table = [System.Data.DataTable]::new()
        $table.Load($command.ExecuteReader())
        return , $table
    }
    finally { $connection.Dispose() }
}

function Format-Name([string]$Name) { '[' + $Name.Replace(']', ']]') + ']' }

$Folder = (New-Item -ItemType Directory -Force -Path $Folder).FullName
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$file = Join-Path $Folder "$Database-$stamp.bak"

# COPY_ONLY: başka bir yedek planı varsa onun zincirini bozmaz.
[void](Invoke-Sql "BACKUP DATABASE $(Format-Name $Database) TO DISK = @file WITH COPY_ONLY, CHECKSUM, INIT" @{ file = $file })
[void](Invoke-Sql 'RESTORE VERIFYONLY FROM DISK = @file WITH CHECKSUM' @{ file = $file })
Write-Output "Yedek alındı ve doğrulandı: $file"

if ($ImageFolder) {
    $zip = Join-Path $Folder "$Database-gorseller-$stamp.zip"
    Compress-Archive -Path (Join-Path $ImageFolder '*') -DestinationPath $zip
    Write-Output "Görseller: $zip"
}

# Yalnızca bu betiğin adlandırdığı dosyalar ve yalnızca yeni yedek doğrulandıktan sonra.
$pattern = '^' + [regex]::Escape($Database) + '(-gorseller)?-\d{8}-\d{6}\.(bak|zip)$'
Get-ChildItem -LiteralPath $Folder -File |
    Where-Object { $_.Name -match $pattern -and $_.LastWriteTime -lt (Get-Date).AddDays(-$KeepDays) } |
    ForEach-Object { Remove-Item -LiteralPath $_.FullName; Write-Output "Eski yedek silindi: $($_.Name)" }
