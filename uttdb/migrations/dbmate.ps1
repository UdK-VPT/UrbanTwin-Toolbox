# Windows PowerShell 5.1 or PowerShell 7; no installation or server service.
$ErrorActionPreference = 'Stop'
try {
    $root = $PSScriptRoot
    $commandName = if ($args.Count -gt 0) { [string]$args[0] } else { '--help' }
    $remaining = @($args | Select-Object -Skip 1)
    switch ($commandName) {
        '--help' { Write-Output 'Usage: .\dbmate.cmd {migrate|status|rollback|new NAME|--version|--help}'; exit 0 }
        '--version' { if ($remaining.Count) { throw 'Unexpected arguments.' } }
        'new' { if ($remaining.Count -ne 1 -or $remaining[0] -cnotmatch '^[a-z][a-z0-9_-]*$') { throw 'Use new followed by a lowercase migration name.' } }
        { $_ -in 'migrate', 'rollback' } { foreach ($item in $remaining) { if ($item -ne '--verbose') { throw "Unsupported argument: $item" } } }
        'status' { foreach ($item in $remaining) { if ($item -notin '--exit-code', '--quiet') { throw "Unsupported argument: $item" } } }
        default { throw "Unsupported command: $commandName" }
    }
    $envFile = Join-Path $root '.env'
    if (-not (Test-Path -LiteralPath $envFile -PathType Leaf)) {
        $rootEnv = Join-Path $root '../../.env'
        if (Test-Path -LiteralPath $rootEnv -PathType Leaf) {
            $envFile = $rootEnv
            [Console]::Error.WriteLine("UTT migrations WARNING: migrations/.env is missing; using repository-root .env ($envFile).")
        } elseif ($commandName -in 'migrate', 'status', 'rollback') {
            throw 'No connection file. Copy migrations/.env.example to migrations/.env and configure it.'
        }
    }
    $version = (Get-Content -LiteralPath (Join-Path $root 'dbmate.version') -Raw).Trim()
    if ($version -notmatch '^\d+\.\d+\.\d+$') { throw 'Invalid dbmate.version.' }
    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw 'Use dbmate.sh on Linux or macOS.' }
    $architecture = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
    if ($architecture -ne 'AMD64') { throw "No pinned Windows binary for $architecture." }
    $asset = 'dbmate-windows-amd64.exe'
    $checksums = @(Get-Content -LiteralPath (Join-Path $root 'checksums.sha256') | Where-Object { $_ -match ('\s+' + [regex]::Escape($asset) + '$') })
    if ($checksums.Count -ne 1) { throw "No unique pinned checksum for $asset." }
    $expected = ($checksums[0] -split '\s+')[0]
    if ($expected -cnotmatch '^[a-f0-9]{64}$') { throw 'Invalid pinned checksum.' }
    $cache = Join-Path $root ".bin/$version/windows/amd64"
    [void](New-Item -ItemType Directory -Force -Path $cache)
    $binary = Join-Path $cache $asset
    if (-not (Test-Path -LiteralPath $binary -PathType Leaf)) {
        $download = Join-Path $cache ([IO.Path]::GetRandomFileName())
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
            Invoke-WebRequest -UseBasicParsing -Uri "https://github.com/amacneil/dbmate/releases/download/v$version/$asset" -OutFile $download
            if ((Get-FileHash -LiteralPath $download -Algorithm SHA256).Hash.ToLowerInvariant() -cne $expected) { throw 'Downloaded binary checksum mismatch.' }
            Move-Item -LiteralPath $download -Destination $binary -Force
        } finally {
            if (Test-Path -LiteralPath $download) { Remove-Item -LiteralPath $download }
        }
    }
    if ((Get-FileHash -LiteralPath $binary -Algorithm SHA256).Hash.ToLowerInvariant() -cne $expected) { throw "Cached binary checksum mismatch; remove $binary and retry." }
    $identifiers = @()
    foreach ($file in Get-ChildItem -LiteralPath (Join-Path $root 'sql') -Filter '*.sql' -File) {
        if ($file.Name -cnotmatch '^([0-9]{14})_[a-z0-9][a-z0-9_-]*\.sql$') { throw "Invalid migration filename: $($file.Name)" }
        $identifiers += $Matches[1]
    }
    if (@($identifiers | Group-Object | Where-Object Count -gt 1).Count) { throw 'Duplicate migration timestamps.' }
    # Dbmate reads dotenv natively; do not evaluate the file as PowerShell code.
    $options = @('--env-file', $envFile, '--driver', 'postgres', '--env', 'DATABASE_URL',
        '--migrations-dir', (Join-Path $root 'sql'), '--migrations-table', 'utt_pkg.schema_migrations',
        '--no-dump-schema', '--migration-lock', '--migration-lock-timeout', '30s')
    if ($commandName -eq 'migrate') {
        & $binary @options status --strict | Out-Null
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    }
    $options += $commandName
    if ($commandName -in 'migrate', 'status', 'rollback') { $options += '--strict' }
    & $binary @options @remaining
    exit $LASTEXITCODE
} catch {
    [Console]::Error.WriteLine("UTT migrations: $($_.Exception.Message)")
    exit 1
}
