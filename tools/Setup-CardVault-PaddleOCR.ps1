<#
.SYNOPSIS
    Provision the real PP-OCRv5 Mobile ONNX models for CardVault.
.DESCRIPTION
    Run once after Phase 003. Downloads public, pinned model files from
    PaddlePaddle's Hugging Face repositories, or uses the optional model-only
    archive. All three SHA-256 hashes and exact byte sizes are verified before
    copying. Does not need tokens, payment, Git, or admin privileges.
    The subsequent Android build packages the models for offline inference.
#>
[CmdletBinding()]
param(
    [string]$ProjectRoot = '',
    [string]$ModelArchive = '',
    [switch]$VerifyOnly
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$scriptDir = [IO.Path]::GetDirectoryName($MyInvocation.MyCommand.Path)
if ([string]::IsNullOrWhiteSpace($ProjectRoot)) {
    $ProjectRoot = [IO.Path]::GetDirectoryName($scriptDir)
}

$files = @(
    @{
        Relative = 'det/inference.onnx'
        Url = 'https://huggingface.co/PaddlePaddle/PP-OCRv5_mobile_det_onnx/resolve/e6f4fa85f00e168c862bc462aebca69eef9b3d3d/inference.onnx'
        Hash = 'a431985659dc921974177a95adcfbb90fd9e51989a5e04d70d0b75f597b6e61d'
        Size = 4826518
    },
    @{
        Relative = 'rec/inference.onnx'
        Url = 'https://huggingface.co/PaddlePaddle/PP-OCRv5_mobile_rec_onnx/resolve/ed152b8b495f84de93cda5709d768548a9127622/inference.onnx'
        Hash = 'da72dc72ca4dc220df0dfde68c1dedc31c58d3e76a25871122e5056227d50092'
        Size = 16534782
    },
    @{
        Relative = 'rec/inference.yml'
        Url = 'https://huggingface.co/PaddlePaddle/PP-OCRv5_mobile_rec_onnx/resolve/ed152b8b495f84de93cda5709d768548a9127622/inference.yml'
        Hash = '5dfeb2777f6d0db8177d8128a8acfcf6e6276dc4ac73ea3bf0dc06d6a5e85d8e'
        Size = 148345
    }
)
function Check-Model {
    param([string]$Path, $Spec)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }
    $item = Get-Item -LiteralPath $Path -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "Refusing linked model file: $Path"
    }
    if ($item.Length -ne $Spec.Size) { return $false }
    return ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ieq $Spec.Hash)
}
function Resolve-UnderRoot {
    param([string]$Root, [string]$Relative)
    $current = $Root
    foreach ($part in $Relative.Split('/')) {
        if ([string]::IsNullOrWhiteSpace($part) -or $part -in @('.', '..')) {
            throw 'Invalid relative model path.'
        }
        $current = Join-Path $current $part
        if (Test-Path -LiteralPath $current) {
            $item = Get-Item -LiteralPath $current -Force
            if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw "Refusing a link or junction: $current"
            }
        }
    }
    return $current
}
$tempDir = $null
$archive = $null
try {
    $rootItem = Get-Item -LiteralPath $ProjectRoot -Force
    if (-not $rootItem.PSIsContainer -or
        ($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw 'Use the actual card_scanner project directory.'
    }
    $root = $rootItem.FullName
    $pubspec = Join-Path $root 'pubspec.yaml'
    if (-not (Test-Path -LiteralPath $pubspec -PathType Leaf) -or
        (Get-Content -LiteralPath $pubspec -Raw -Encoding UTF8) -notmatch '(?m)^name:\s*card_scanner\s*$') {
        throw 'This setup is only for the card_scanner project.'
    }
    $sdkBuild = Resolve-UnderRoot -Root $root -Relative 'android/ppocr-sdk/build.gradle'
    if (-not (Test-Path -LiteralPath $sdkBuild -PathType Leaf)) {
        throw 'Phase 003 must be installed before model setup.'
    }
    $assetRootRelative = 'android/ppocr-sdk/src/main/assets/cardvault_paddle'
    $missing = @()
    foreach ($spec in $files) {
        $target = Resolve-UnderRoot -Root $root -Relative "$assetRootRelative/$($spec.Relative)"
        if (Check-Model -Path $target -Spec $spec) {
            Write-Host "PASS     $($spec.Relative)" -ForegroundColor Green
        } elseif (Test-Path -LiteralPath $target) {
            throw "Existing asset does not match the official model: $target. Keep a backup and remove/rename it before retrying."
        } else {
            $missing += $spec
            Write-Host "MISSING  $($spec.Relative)" -ForegroundColor Yellow
        }
    }
    if ($missing.Count -eq 0) {
        Write-Host 'SUCCESS: All three PaddleOCR model assets verified.' -ForegroundColor Green
        exit 0
    }
    if ($VerifyOnly) {
        Write-Host 'Models are not installed. Verify-only did not write anything.'
        exit 1
    }

    $tempDir = Join-Path ([IO.Path]::GetTempPath()) ('cardvault-models-' + [Guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($tempDir)
    if (-not [string]::IsNullOrWhiteSpace($ModelArchive)) {
        $archiveItem = Get-Item -LiteralPath $ModelArchive -Force
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $archive = [IO.Compression.ZipFile]::OpenRead($archiveItem.FullName)
        Write-Host 'Using verified model-only archive.'
    } else {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Write-Host 'Downloading public PP-OCRv5 Mobile weights. No API key is used.'
    }

    # Stage and verify every missing model before placing any in the project.
    foreach ($spec in $missing) {
        $staged = Join-Path $tempDir ($spec.Relative.Replace('/', '_'))
        Write-Host "Preparing $($spec.Relative) ..."
        if ($null -ne $archive) {
            $entry = $archive.Entries | Where-Object { $_.FullName -ceq $spec.Relative }
            if (@($entry).Count -ne 1 -or $entry.Length -ne $spec.Size) {
                throw "Model archive has missing/invalid entry: $($spec.Relative)"
            }
            $inputStream = $entry.Open()
            try {
                $outputStream = [IO.File]::Create($staged)
                try { $inputStream.CopyTo($outputStream) } finally { $outputStream.Dispose() }
            } finally { $inputStream.Dispose() }
        } else {
            Invoke-WebRequest -Uri $spec.Url -OutFile $staged -UseBasicParsing -TimeoutSec 300
        }
        if (-not (Check-Model -Path $staged -Spec $spec)) {
            throw "Download checksum failed: $($spec.Relative). No unverified asset was installed."
        }
        Write-Host "VERIFIED $($spec.Relative)" -ForegroundColor Green
    }

    foreach ($spec in $missing) {
        $target = Resolve-UnderRoot -Root $root -Relative "$assetRootRelative/$($spec.Relative)"
        $staged = Join-Path $tempDir ($spec.Relative.Replace('/', '_'))
        if (Test-Path -LiteralPath $target) {
            if (-not (Check-Model -Path $target -Spec $spec)) {
                throw "Asset appeared or changed during setup: $target"
            }
            continue
        }
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
        # No overwrite if a file appears between checks.
        [IO.File]::Copy($staged, $target, $false)
        if (-not (Check-Model -Path $target -Spec $spec)) {
            throw "Installed model failed verification: $target"
        }
        Write-Host "INSTALLED $($spec.Relative)" -ForegroundColor Green
    }
    Write-Host 'SUCCESS: All three model assets are ready. Rebuild the Android app.' -ForegroundColor Green
    Write-Host 'flutter clean'
    Write-Host 'flutter pub get'
    Write-Host 'flutter run'
    exit 0
} catch {
    Write-Host "FAIL: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Existing valid models were preserved. The Flutter app can continue using ML Kit without PaddleOCR.'
    exit 1
} finally {
    if ($null -ne $archive) { $archive.Dispose() }
    if ($null -ne $tempDir -and (Test-Path -LiteralPath $tempDir)) {
        try { Remove-Item -LiteralPath $tempDir -Recurse -Force } catch {
            Write-Warning "Could not clean temporary directory: $tempDir"
        }
    }
}
