/*
  API'nin veritabanı hesabı: en az yetki (docs/DEPLOYMENT.md).
  Hesap veriyi okur ve yazar; tablo oluşturamaz, silemez, denetim kaydını ve migration geçmişini silemez.
  Şemayı yönetici hesabıyla "KatalogSiparis.Api migrate" günceller; önce o, sonra bu betik çalıştırılır.

  sqlcmd -S .\SQLEXPRESS -E -C -b -i app-login.sql -v Login="NT AUTHORITY\LOCAL SERVICE" Database="KatalogSiparis"
  Betik yeniden çalıştırılabilir.
*/
SET NOCOUNT ON;
USE [$(Database)];
GO
IF SUSER_ID(N'$(Login)') IS NULL
    CREATE LOGIN [$(Login)] FROM WINDOWS;
IF IS_SRVROLEMEMBER(N'sysadmin', N'$(Login)') = 1
    THROW 50001, N'Bu hesap sysadmin; sınırlama işe yaramaz. API için ayrı bir Windows hesabı kullanın.', 1;
GO
IF USER_ID(N'katalog_api') IS NULL
    CREATE USER [katalog_api] FOR LOGIN [$(Login)];
ALTER ROLE [db_datareader] ADD MEMBER [katalog_api];
ALTER ROLE [db_datawriter] ADD MEMBER [katalog_api];
DENY DELETE ON [dbo].[AuditLogs] TO [katalog_api];
DENY INSERT, UPDATE, DELETE ON [dbo].[__EFMigrationsHistory] TO [katalog_api];
GO
PRINT N'katalog_api hazır.';
