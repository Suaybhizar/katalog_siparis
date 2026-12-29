<#
.SYNOPSIS
  Yedeğin gerçekten geri yüklenebildiğini dener; asıl veritabanına dokunmaz.
.DESCRIPTION
  Yedeği "<Database>_RestoreTest" adıyla yükler, DBCC CHECKDB çalıştırır, tabloların satır sayılarını asıl
  veritabanıyla karşılaştırır ve deneme veritabanını siler. Yedekten sonra veri değiştiyse sayılar farklı çıkabilir.
.EXAMPLE
  pwsh backend/scripts/restore-test.ps1 -Server SUAYB -BackupFile D:\Yedek\KatalogSiparis-20261229-030000.bak
#>
param(
    [Parameter(Mandatory)] [string]$Server,
    [string]$Database = 'KatalogSiparis',
    [Parameter(Mandatory)] [string]$BackupFile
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

$testDatabase = "${Database}_RestoreTest"
$exists = Invoke-Sql 'SELECT DB_ID(@name) AS Id' @{ name = $testDatabase }
if ($exists.Rows[0].Id -isnot [DBNull]) {
    throw "$testDatabase zaten var. Bu betik var olan bir veritabanının üzerine yazmaz; önce onu kontrol edip kendiniz silin."
}

$dataPath = (Invoke-Sql "SELECT CAST(SERVERPROPERTY('InstanceDefaultDataPath') AS nvarchar(4000)) AS Path").Rows[0].Path
$moves = @()
foreach ($row in (Invoke-Sql 'RESTORE FILELISTONLY FROM DISK = @file' @{ file = $BackupFile }).Rows) {
    $target = Join-Path $dataPath "$testDatabase-$($row.FileId)$(if ($row.Type -eq 'L') { '.ldf' } else { '.mdf' })"
    $moves += "MOVE N'$($row.LogicalName.Replace("'", "''"))' TO N'$($target.Replace("'", "''"))'"
}

$countSql = @'
SELECT s.name + '.' + t.name AS TableName, SUM(p.rows) AS Total
FROM {0}.sys.tables t
JOIN {0}.sys.schemas s ON s.schema_id = t.schema_id
JOIN {0}.sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
GROUP BY s.name, t.name ORDER BY 1
'@

[void](Invoke-Sql "RESTORE DATABASE $(Format-Name $testDatabase) FROM DISK = @file WITH CHECKSUM, $($moves -join ', ')" @{ file = $BackupFile })
try {
    [void](Invoke-Sql "DBCC CHECKDB ($(Format-Name $testDatabase)) WITH NO_INFOMSGS")
    $source = @{}
    foreach ($row in (Invoke-Sql ($countSql -f (Format-Name $Database))).Rows) { $source[$row.TableName] = $row.Total }
    $different = 0
    foreach ($row in (Invoke-Sql ($countSql -f (Format-Name $testDatabase))).Rows) {
        $same = $source[$row.TableName] -eq $row.Total
        if (-not $same) { $different++ }
        Write-Output ('{0,-6} {1,-35} asıl={2} yedek={3}' -f $(if ($same) { 'OK' } else { 'FARKLI' }), $row.TableName, $source[$row.TableName], $row.Total)
    }
}
finally {
    # Yalnızca bu çalıştırmada oluşturulan deneme veritabanı.
    [void](Invoke-Sql "ALTER DATABASE $(Format-Name $testDatabase) SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE $(Format-Name $testDatabase)")
}
if ($different -gt 0) { Write-Warning "$different tabloda satır sayısı farklı."; exit 1 }
Write-Output 'Yedek geri yüklendi, bütünlük denetimi temiz, satır sayıları aynı.'
