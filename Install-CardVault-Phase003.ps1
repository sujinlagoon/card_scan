<#
.SYNOPSIS
    Apply the third CardVault Flutter scanner enhancement without Git.
.DESCRIPTION
    Put this script and CardVault-Phase003.json beside your project's
    pubspec.yaml. First run with -VerifyOnly, then run without that switch.
    Only the 43 listed source/config/test files are eligible for changes.
    No network access, admin privileges, or full project replacement.
    A changed local file causes verification to fail instead of overwriting
    your work. Backups are made before installation, and completed changes
    are rolled back if installation fails.
#>
[CmdletBinding()]
param(
    [switch]$VerifyOnly,
    [string]$ProjectRoot = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$UpdateId = 'CardVault-Phase003'
$PayloadName = 'CardVault-Phase003.json'
$ExpectedPayloadHash = '41715fdac46c50f7fcc99832f7a4875fc4f601ba0d43b897becb6b83cf961a31'
$Utf8 = [System.Text.UTF8Encoding]::new($false, $true)
$InstallerDirectory = [IO.Path]::GetDirectoryName($MyInvocation.MyCommand.Path)
if ([string]::IsNullOrWhiteSpace($ProjectRoot)) {
    $ProjectRoot = $InstallerDirectory
}


function Get-BytesHash {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Bytes)
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $digest = $sha.ComputeHash($Bytes)
        return ([BitConverter]::ToString($digest)).Replace('-', '').ToLowerInvariant()
    } finally {
        $sha.Dispose()
    }
}

function Get-TextHash {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][byte[]]$Bytes)
    # Permit LF vs CRLF and an optional UTF-8 BOM, but no source-code edits.
    $text = $Utf8.GetString($Bytes).TrimStart([char]0xFEFF)
    $text = $text.Replace("`r`n", "`n")
    return Get-BytesHash -Bytes ($Utf8.GetBytes($text))
}

function Get-CheckedPath {
    param([string]$Root, [string]$RelativePath, [switch]$Directory)
    if ($RelativePath -notmatch '^[A-Za-z0-9._/-]+$') {
        throw "Unsafe relative path: $RelativePath"
    }
    $parts = @($RelativePath.Split('/'))
    if ($parts.Count -eq 0) { throw 'Empty relative path.' }
    $current = $Root
    for ($i = 0; $i -lt $parts.Count; $i++) {
        $part = $parts[$i]
        if ([string]::IsNullOrWhiteSpace($part) -or $part -in @('.', '..') -or
            $part.EndsWith('.')) {
            throw "Unsafe path segment: $RelativePath"
        }
        $current = Join-Path -Path $current -ChildPath $part
        if (Test-Path -LiteralPath $current) {
            $item = Get-Item -LiteralPath $current -Force
            if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw "Refusing to write through a link or junction: $current"
            }
            $wantDirectory = $Directory -or ($i -lt $parts.Count - 1)
            if ($wantDirectory -and -not $item.PSIsContainer) {
                throw "Expected a directory, found a file: $current"
            }
            if (-not $wantDirectory -and $item.PSIsContainer) {
                throw "Expected a file, found a directory: $current"
            }
        }
    }
    return $current
}

function Get-ExistingHash {
    param([string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Assert-CurrentFile {
    param($Item)
    $target = Get-CheckedPath -Root $script:Root -RelativePath $Item.Relative
    if ($Item.Action -eq 'ADD') {
        if (Test-Path -LiteralPath $target) {
            throw "A file appeared after verification: $($Item.Relative)"
        }
    } else {
        if (-not (Test-Path -LiteralPath $target -PathType Leaf)) {
            throw "File disappeared after verification: $($Item.Relative)"
        }
        if ((Get-ExistingHash -Path $target) -ne $Item.CurrentHash) {
            throw "File changed after verification: $($Item.Relative)"
        }
    }
}

function Write-TargetAtomic {
    param([string]$Path, [byte[]]$Bytes, [bool]$ReplaceExisting)
    $parent = [IO.Path]::GetDirectoryName($Path)
    [void][IO.Directory]::CreateDirectory($parent)
    $temp = Join-Path -Path $parent -ChildPath ('.cardvault-' + [Guid]::NewGuid().ToString('N') + '.tmp')
    try {
        [IO.File]::WriteAllBytes($temp, $Bytes)
        if ($ReplaceExisting) {
            # Temp file and destination are on the same filesystem.
            [IO.File]::Replace($temp, $Path, [NullString]::Value)
        } else {
            # Move does not overwrite a newly-created destination.
            [IO.File]::Move($temp, $Path)
        }
    } finally {
        if ([IO.File]::Exists($temp)) {
            try { [IO.File]::Delete($temp) } catch {
                Write-Warning "Could not remove temporary file: $temp"
            }
        }
    }
}

try {
    $rootItem = Get-Item -LiteralPath $ProjectRoot -Force
    if (-not $rootItem.PSIsContainer) { throw 'ProjectRoot must be a folder.' }
    if (($rootItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw 'ProjectRoot is a link/junction. Use the actual project folder.'
    }
    $script:Root = $rootItem.FullName
    $pubspec = Get-CheckedPath -Root $script:Root -RelativePath 'pubspec.yaml'
    if (-not (Test-Path -LiteralPath $pubspec -PathType Leaf)) {
        throw 'pubspec.yaml not found. Put both update files in the card_scanner project root.'
    }
    if ((Get-Content -LiteralPath $pubspec -Raw -Encoding UTF8) -notmatch '(?m)^name:\s*card_scanner\s*$') {
        throw 'This installer is for the card_scanner Flutter project only.'
    }

    $payloadPath = Join-Path -Path $InstallerDirectory -ChildPath $PayloadName
    if (-not (Test-Path -LiteralPath $payloadPath -PathType Leaf)) {
        throw "Missing $PayloadName. Put it beside this installer."
    }
    if ((Get-ExistingHash -Path $payloadPath) -ne $ExpectedPayloadHash) {
        throw 'Payload checksum mismatch. Download the original matching JSON again.'
    }
    $payload = Get-Content -LiteralPath $payloadPath -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($payload.schema -ne 1 -or $payload.updateId -ne $UpdateId -or
        $payload.projectName -ne 'card_scanner' -or @($payload.entries).Count -ne 43) {
        throw 'Unexpected update manifest.'
    }

    Write-Host "Project : $script:Root"
    Write-Host "Update  : $UpdateId"
    Write-Host 'Checking payload and local source files...'
    $plan = @()
    $conflicts = @()
    $already = 0
    $seen = @{}

    foreach ($entry in $payload.entries) {
        $relative = [string]$entry.path
        if ($seen.ContainsKey($relative)) { throw "Duplicate file in payload: $relative" }
        $seen[$relative] = $true
        $target = Get-CheckedPath -Root $script:Root -RelativePath $relative
        $newBytes = [Convert]::FromBase64String([string]$entry.contentBase64)
        if ((Get-BytesHash -Bytes $newBytes) -ne $entry.newSha256 -or
            (Get-TextHash -Bytes $newBytes) -ne $entry.newTextSha256) {
            throw "Invalid payload content: $relative"
        }

        $exists = Test-Path -LiteralPath $target -PathType Leaf
        if (-not $exists) {
            if ($null -ne $entry.baseSha256) {
                $conflicts += "$relative (original file is missing)"
                Write-Host "CONFLICT  $relative (missing)" -ForegroundColor Red
                continue
            }
            $plan += [pscustomobject]@{
                Relative = $relative; Target = $target; Action = 'ADD'
                CurrentHash = $null; NewHash = $entry.newSha256; Bytes = $newBytes
            }
            Write-Host "ADD       $relative" -ForegroundColor Cyan
            continue
        }

        $currentBytes = [IO.File]::ReadAllBytes($target)
        $currentHash = Get-BytesHash -Bytes $currentBytes
        $currentTextHash = Get-TextHash -Bytes $currentBytes

        if ($currentHash -eq $entry.newSha256 -or $currentTextHash -eq $entry.newTextSha256) {
            $already++
            Write-Host "CURRENT   $relative" -ForegroundColor DarkGreen
            continue
        }
        if ($null -eq $entry.baseSha256 -or
            ($currentHash -ne $entry.baseSha256 -and $currentTextHash -ne $entry.baseTextSha256)) {
            $conflicts += "$relative (local edits or different version)"
            Write-Host "CONFLICT  $relative (local edits or different version)" -ForegroundColor Red
            continue
        }

        $plan += [pscustomobject]@{
            Relative = $relative; Target = $target; Action = 'UPDATE'
            CurrentHash = $currentHash; NewHash = $entry.newSha256; Bytes = $newBytes
        }
        Write-Host "UPDATE    $relative" -ForegroundColor Cyan
    }

    if ($conflicts.Count -gt 0) {
        Write-Host '' 
        Write-Host 'FAIL: The project has missing or edited update files. Nothing was written.' -ForegroundColor Red
        foreach ($conflict in $conflicts) { Write-Host "  $conflict" }
        Write-Host 'Share these file names (and your current versions if needed) for a compatible update. Do not overwrite them manually.'
        exit 1
    }

    Write-Host ''
    Write-Host "PASS: $($plan.Count) file(s) ready, $already already current." -ForegroundColor Green
    if ($VerifyOnly) {
        Write-Host 'Verify-only mode: no project files or backups were written.'
        exit 0
    }

    if ($plan.Count -eq 0) {
        Write-Host 'Update already installed. No files changed.'
        exit 0
    }

    # Recheck the plan and save originals before changing any project file.
    foreach ($item in $plan) { Assert-CurrentFile -Item $item }
    $tag = $UpdateId + '-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [Guid]::NewGuid().ToString('N').Substring(0,8)
    $backup = Get-CheckedPath -Root $script:Root -RelativePath ".cardvault-updates/$tag" -Directory
    [void][IO.Directory]::CreateDirectory($backup)
    $backupFiles = Join-Path -Path $backup -ChildPath 'files'
    [void][IO.Directory]::CreateDirectory($backupFiles)
    $record = @()

    foreach ($item in $plan) {
        Assert-CurrentFile -Item $item
        if ($item.Action -eq 'UPDATE') {
            $copy = Get-CheckedPath -Root $backupFiles -RelativePath $item.Relative
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($copy))
            [IO.File]::Copy($item.Target, $copy, $false)
            if ((Get-ExistingHash -Path $copy) -ne $item.CurrentHash) {
                throw "Backup verification failed: $($item.Relative)"
            }
        }
        $record += [pscustomobject]@{
            path = $item.Relative; action = $item.Action
            previousSha256 = $item.CurrentHash; installedSha256 = $item.NewHash
        }
    }
    $backupInfo = [ordered]@{
        updateId = $UpdateId; projectRoot = $script:Root
        createdAt = (Get-Date).ToString('o'); entries = $record
    }
    $manifestPath = Join-Path -Path $backup -ChildPath 'backup-manifest.json'
    $backupInfo | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $manifestPath -Encoding UTF8
    Write-Host "Backup  : $backup"

    $applied = @()
    try {
        foreach ($item in $plan) {
            Assert-CurrentFile -Item $item
            Write-TargetAtomic -Path $item.Target -Bytes $item.Bytes -ReplaceExisting ($item.Action -eq 'UPDATE')
            $applied += $item
            if ((Get-ExistingHash -Path $item.Target) -ne $item.NewHash) {
                throw "Installed file verification failed: $($item.Relative)"
            }
            Write-Host "APPLIED   $($item.Relative)" -ForegroundColor Green
        }
    } catch {
        $installError = $_.Exception.Message
        Write-Host "Install failed: $installError" -ForegroundColor Red
        Write-Host 'Attempting to restore the files already changed...'
        $rollbackErrors = @()
        for ($i = $applied.Count - 1; $i -ge 0; $i--) {
            $item = $applied[$i]
            try {
                $target = Get-CheckedPath -Root $script:Root -RelativePath $item.Relative
                # Never delete/overwrite a subsequent manual change.
                if (-not (Test-Path -LiteralPath $target -PathType Leaf) -or
                    (Get-ExistingHash -Path $target) -ne $item.NewHash) {
                    throw 'Current file no longer matches installed content.'
                }
                if ($item.Action -eq 'ADD') {
                    [IO.File]::Delete($target)
                } else {
                    $copy = Get-CheckedPath -Root $backupFiles -RelativePath $item.Relative
                    if ((Get-ExistingHash -Path $copy) -ne $item.CurrentHash) {
                        throw 'Backup checksum mismatch.'
                    }
                    Write-TargetAtomic -Path $target -Bytes ([IO.File]::ReadAllBytes($copy)) -ReplaceExisting $true
                    if ((Get-ExistingHash -Path $target) -ne $item.CurrentHash) {
                        throw 'Restored file checksum mismatch.'
                    }
                }
                Write-Host "RESTORED  $($item.Relative)"
            } catch {
                $rollbackErrors += "$($item.Relative): $($_.Exception.Message)"
            }
        }
        if ($rollbackErrors.Count -gt 0) {
            Write-Host 'Automatic rollback was incomplete. Original files remain in the backup.' -ForegroundColor Red
            foreach ($err in $rollbackErrors) { Write-Host "  $err" }
        } else {
            Write-Host 'Completed file changes were rolled back.'
        }
        Write-Host "Backup: $backup"
        exit 1
    }

    Write-Host ''
    Write-Host "SUCCESS: $($applied.Count) file(s) installed. $already file(s) already current." -ForegroundColor Green
    Write-Host "Backup: $backup"
    Write-Host 'Run these commands next from the project folder:'
    Write-Host '  powershell -ExecutionPolicy Bypass -File .\tools\Setup-CardVault-PaddleOCR.ps1'
    Write-Host '  flutter clean'
    Write-Host '  flutter pub get'
    Write-Host '  flutter analyze'
    Write-Host '  flutter test'
    Write-Host '  flutter run'
    exit 0
} catch {
    Write-Host "FAIL: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
