<#
.SYNOPSIS
  Otomatik sürüm yayınını kurar: imza anahtarı, sürüm deposu ve GitHub ayarları.
.DESCRIPTION
  Bir kez çalıştırılır. Anahtar proje klasörünün dışında üretilir; şifre ekrana, dosyaya veya komut geçmişine yazılmaz.
  GitHub'a anahtar, şifre ve sürüm deposunun belirteci şifreli "secret" olarak yüklenir (docs/KURULUM.md).
  Anahtar zaten varsa yenisi üretilmez, var olan yüklenir.
.EXAMPLE
  pwsh tool/setup_release_signing.ps1
#>
param(
    [string]$KeyFile = (Join-Path $HOME 'anahtarlar\katalog-siparis.p12'),
    [string]$KeyTool = 'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false

function Assert-Exit([string]$Message) { if ($LASTEXITCODE -ne 0) { throw $Message } }

function Read-Password([string]$Prompt) {
    [System.Net.NetworkCredential]::new('', (Read-Host $Prompt -AsSecureString)).Password
}

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { throw 'GitHub CLI (gh) kurulu değil: https://cli.github.com' }
if (-not (Test-Path -LiteralPath $KeyTool)) { throw "keytool bulunamadı: $KeyTool (-KeyTool ile yolunu verin)" }

$project = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$KeyFile = [System.IO.Path]::GetFullPath($KeyFile)
if ($KeyFile.StartsWith($project + '\', [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Anahtar proje klasörünün dışında durmalı.'
}

Push-Location $project
try {
    $repo = gh repo view --json nameWithOwner --jq .nameWithOwner
    Assert-Exit 'GitHub deposu okunamadı. Önce: gh auth login'
    $releases = "$($repo.Split('/')[0])/katalog-siparis-surumler"
    Write-Output "Kod deposu: $repo"
    Write-Output "Sürüm deposu: $releases"

    # 1. Anahtar
    $isNew = -not (Test-Path -LiteralPath $KeyFile)
    Write-Output $(if ($isNew) { "`nYeni anahtar: $KeyFile" } else { "`nVar olan anahtar kullanılacak: $KeyFile" })
    $password = Read-Password 'Anahtar şifresi (en az 12 karakter, Türkçe harf kullanmayın)'
    if ($password -notmatch '^[\x21-\x7E]{12,}$') { throw 'Şifre en az 12 karakter olmalı; boşluk ve Türkçe harf içermemeli.' }
    if ($isNew -and $password -cne (Read-Password 'Şifre (tekrar)')) { throw 'Şifreler aynı değil.' }

    $env:KATALOG_KEY_PASSWORD = $password
    if ($isNew) {
        [void](New-Item -ItemType Directory -Force -Path (Split-Path $KeyFile))
        & $KeyTool -genkeypair -keystore $KeyFile -storetype PKCS12 -alias katalog -keyalg RSA -keysize 4096 `
            -validity 10000 -dname 'CN=Katalog Siparis' -storepass:env KATALOG_KEY_PASSWORD
        Assert-Exit 'Anahtar üretilemedi.'
    }
    $certificate = & $KeyTool -list -v -keystore $KeyFile -alias katalog -storepass:env KATALOG_KEY_PASSWORD
    Assert-Exit 'Anahtar açılamadı: şifre yanlış veya "katalog" adlı anahtar yok.'
    Write-Output (($certificate | Select-String 'SHA256:' | Select-Object -First 1).Line.Trim())

    # 2. Sürüm deposu: yalnızca APK ve update.json durur, kod durmaz.
    gh repo view $releases --json name *> $null
    if ($LASTEXITCODE -ne 0) {
        Write-Output "`n$releases yok. Uygulamalar şifresiz indirebilsin diye HERKESE AÇIK oluşturulacak; içinde kod olmaz."
        if ((Read-Host 'Oluşturulsun mu? (e/h)') -ne 'e') { throw 'Sürüm deposu olmadan yayın yapılamaz.' }
        gh repo create $releases --public --add-readme --description 'Katalog ve Sipariş uygulaması sürümleri'
        Assert-Exit 'Sürüm deposu oluşturulamadı.'
    }

    # 3. Belirteç: yalnızca sürüm deposuna yazabilir.
    Write-Output @"

GitHub'da belirteç oluşturun: https://github.com/settings/personal-access-tokens/new
  Repository access : Only select repositories -> katalog-siparis-surumler
  Permissions       : Contents -> Read and write (başka izin vermeyin)
  Expiration        : en fazla 1 yıl; bitince bu betiği yeniden çalıştırın
"@
    $token = Read-Password 'Belirteç (görünmez)'
    if ($token -notmatch '^github_pat_\w+$') { throw 'Sınırlı yetkili (fine-grained) belirteç bekleniyor: github_pat_ ile başlar.' }

    # 4. Secret'lar: değerler komut satırına değil, standart girdiye yazılır.
    [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($KeyFile)) | gh secret set ANDROID_KEYSTORE_BASE64 --repo $repo
    Assert-Exit 'Anahtar yüklenemedi.'
    $password | gh secret set ANDROID_KEYSTORE_PASSWORD --repo $repo
    Assert-Exit 'Şifre yüklenemedi.'
    $token | gh secret set RELEASES_TOKEN --repo $repo
    Assert-Exit 'Belirteç yüklenemedi.'

    # 5. Sunucu adresi
    $address = Read-Host "`nSunucu adresi, örnek https://katalog.sirket.com/api/v1 (henüz yoksa boş bırakın)"
    if ($address) {
        if ($address -notmatch '^https://[^\s/]+/api/v1$') { throw 'Adres https ile başlamalı ve /api/v1 ile bitmeli.' }
        gh variable set API_BASE_URL --repo $repo --body $address
        Assert-Exit 'Adres kaydedilemedi.'
    }
    else {
        Write-Output "Adres verilene kadar sürüm çıkmaz. Sonra: gh variable set API_BASE_URL --repo $repo --body https://.../api/v1"
    }

    Write-Output "`nKurulum tamam."
    Write-Warning "Anahtarı ($KeyFile) ve şifresini en az iki ayrı yerde yedekleyin. Kaybolursa kurulu uygulamalar bir daha güncellenemez."
}
finally {
    Remove-Item Env:KATALOG_KEY_PASSWORD -ErrorAction SilentlyContinue
    Pop-Location
}
