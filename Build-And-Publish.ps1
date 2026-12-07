param(
    [string]$Version = '',
    [string]$Notes = '',
    [string]$SourceEvalDir = 'D:\Game\VIAM-AutoHost-Full (5)\VIAM-Server\eval-classes',
    [switch]$NoPush,
    [switch]$NoCommit
)

$ErrorActionPreference = 'Stop'

$repoRoot = $PSScriptRoot
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$patchListFile = Join-Path $repoRoot 'patch-files.txt'
$patchZipPath = Join-Path $repoRoot 'patch.zip'
$manifestPath = Join-Path $repoRoot 'manifest.json'

if ([string]::IsNullOrWhiteSpace($Version)) {
    $Version = Get-Date -Format 'yyyy.MM.dd.HHmm'
}
if ($Version -cnotmatch '^[A-Za-z0-9._\-]{1,64}$') {
    throw "Invalid Version '$Version'. Use only letters, digits, '.', '_', '-'."
}
if ([string]::IsNullOrWhiteSpace($Notes)) {
    $Notes = "Server patch $Version"
}
if (!(Test-Path -LiteralPath $patchListFile -PathType Leaf)) {
    throw "Missing patch-files.txt at $patchListFile"
}
if (!(Test-Path -LiteralPath $SourceEvalDir -PathType Container)) {
    throw "Missing SourceEvalDir: $SourceEvalDir"
}

$relFiles = New-Object System.Collections.Generic.List[string]
foreach ($line in [IO.File]::ReadAllLines($patchListFile, [Text.Encoding]::UTF8)) {
    $trimmed = $line.Trim()
    if ([string]::IsNullOrWhiteSpace($trimmed) -or $trimmed.StartsWith('#')) {
        continue
    }
    $norm = ($trimmed -replace '\\', '/').TrimStart('/')
    if ($norm -cnotmatch '^[A-Za-z0-9_/\$\-\.]+\.class$' -or $norm.Contains('..')) {
        throw "Invalid class path in patch-files.txt: '$trimmed'"
    }
    $relFiles.Add($norm)
}

if ($relFiles.Count -eq 0) {
    throw 'patch-files.txt has no class files listed.'
}

$resolvedSources = New-Object System.Collections.Generic.List[object]
foreach ($rel in $relFiles) {
    $srcPath = Join-Path $SourceEvalDir ($rel -replace '/', '\')
    if (!(Test-Path -LiteralPath $srcPath -PathType Leaf)) {
        throw "Missing source class file: $srcPath"
    }
    $bytes = [IO.File]::ReadAllBytes($srcPath)
    if ($bytes.Length -lt 8 -or $bytes[0] -ne 0xCA -or $bytes[1] -ne 0xFE -or $bytes[2] -ne 0xBA -or $bytes[3] -ne 0xBE) {
        throw "Invalid class magic bytes (expected CAFEBABE): $srcPath"
    }
    $major = ($bytes[6] -shl 8) -bor $bytes[7]
    if ($major -gt 65) {
        throw "Class major version $major > 65 (Java 21) in $srcPath"
    }
    $resolvedSources.Add([pscustomobject]@{
        RelPath = $rel
        FullPath = $srcPath
        EntryName = "eval-classes/$rel"
    })
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$tmpZip = Join-Path $repoRoot 'patch.zip.tmp'
if (Test-Path -LiteralPath $tmpZip) {
    Remove-Item -LiteralPath $tmpZip -Force
}

$zip = [System.IO.Compression.ZipFile]::Open($tmpZip, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($item in $resolvedSources) {
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $item.FullPath, $item.EntryName, [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
    }
} finally {
    $zip.Dispose()
}

if (Test-Path -LiteralPath $patchZipPath) {
    Remove-Item -LiteralPath $patchZipPath -Force
}
Move-Item -LiteralPath $tmpZip -Destination $patchZipPath -Force

$sha256 = ((Get-FileHash -LiteralPath $patchZipPath -Algorithm SHA256).Hash).ToLowerInvariant()
$updatedAt = [DateTimeOffset]::Now.ToString('o')
$filesOut = @($resolvedSources | ForEach-Object { $_.EntryName })

$manifestObj = [ordered]@{
    version   = $Version
    updatedAt = $updatedAt
    notes     = $Notes
    patchUrl  = 'https://raw.githubusercontent.com/TTPzZ/Auto_Update_NRO/main/patch.zip'
    sha256    = $sha256
    files     = $filesOut
}
$manifestJson = ($manifestObj | ConvertTo-Json -Depth 4) + "`r`n"
[IO.File]::WriteAllText($manifestPath, $manifestJson, $utf8NoBom)

Write-Host ("Built patch.zip ({0} bytes, {1} files)" -f (Get-Item -LiteralPath $patchZipPath).Length, $filesOut.Count)
Write-Host "Version : $Version"
Write-Host "SHA256  : $sha256"

if (!$NoCommit) {
    Push-Location $repoRoot
    try {
        $toStage = @('manifest.json', 'patch.zip', 'patch-files.txt', 'README.md', '.gitignore', 'Build-And-Publish.ps1', 'Dong-Goi-Va-Push.cmd')
        & git add -- @toStage
        if ($LASTEXITCODE -ne 0) { throw "git add failed with exit code $LASTEXITCODE" }

        & git diff --cached --quiet
        if ($LASTEXITCODE -eq 0) {
            Write-Host 'No staged changes to commit.'
        } else {
            & git commit -m "Release server patch $Version"
            if ($LASTEXITCODE -ne 0) { throw "git commit failed with exit code $LASTEXITCODE" }
        }

        if (!$NoPush) {
            $remoteHead = & git ls-remote --heads origin main
            if ($LASTEXITCODE -eq 0 -and $remoteHead) {
                & git pull --rebase --autostash origin main
                if ($LASTEXITCODE -ne 0) { throw "git pull --rebase failed with exit code $LASTEXITCODE" }
            }
            & git push -u origin main
            if ($LASTEXITCODE -ne 0) { throw "git push failed with exit code $LASTEXITCODE" }
            Write-Host 'Pushed to origin/main successfully.'
        }
    } finally {
        Pop-Location
    }
}
