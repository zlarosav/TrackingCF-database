param(
    [string]$DatabaseUrl = $env:DATABASE_URL,
    [string]$EnvFile = "",
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RootDir = Split-Path -Parent $ScriptDir
$MigrationsDir = Join-Path $RootDir "migrations"

if (-not $EnvFile) {
    $EnvFile = Join-Path $RootDir ".env"
}

if (Test-Path $EnvFile) {
    Get-Content $EnvFile | ForEach-Object {
        $line = $_.Trim()
        if (-not $line -or $line.StartsWith("#")) { return }
        $parts = $line -split "=", 2
        if ($parts.Count -eq 2) {
            $key = $parts[0].Trim()
            $val = $parts[1].Trim().Trim('"').Trim("'")
            if (-not [Environment]::GetEnvironmentVariable($key)) {
                [Environment]::SetEnvironmentVariable($key, $val, "Process")
            }
        }
    }
}

if (-not $DatabaseUrl -and $env:DATABASE_URL) {
    $DatabaseUrl = $env:DATABASE_URL
}

function Find-PsqlPath {
    $cmd = Get-Command psql -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $candidates = Get-ChildItem "C:\Program Files\PostgreSQL\*\bin\psql.exe" -ErrorAction SilentlyContinue | Sort-Object FullName -Descending
    if ($candidates) { return $candidates[0].FullName }
    return $null
}

$PsqlBin = Find-PsqlPath
$UseDocker = $false
if (-not $PsqlBin) {
    $dockerCmd = Get-Command docker -ErrorAction SilentlyContinue
    if (-not $dockerCmd) {
        throw "Neither psql.exe nor docker was found. Install PostgreSQL client tools or Docker."
    }
    $UseDocker = $true
}

function Invoke-Psql {
    param(
        [string[]]$ExtraArgs,
        [string]$FilePath = "",
        [string]$SqlCommand = ""
    )

    $baseArgs = @("-w", "-v", "ON_ERROR_STOP=1")
    if ($DatabaseUrl) {
        $connArgs = @("-d", $DatabaseUrl)
    } else {
        $dbHost = if ($env:DB_HOST) { $env:DB_HOST } else { "localhost" }
        $dbPort = if ($env:DB_PORT) { $env:DB_PORT } else { "5432" }
        $dbUser = if ($env:DB_USER) { $env:DB_USER } else { "postgres" }
        $dbName = if ($env:DB_NAME) { $env:DB_NAME } else { "tracking_cf" }
        if ($env:DB_PASSWORD) { $env:PGPASSWORD = $env:DB_PASSWORD }
        if ($env:DB_SSL -eq "true") { $env:PGSSLMODE = "require" }
        $connArgs = @("-h", $dbHost, "-p", $dbPort, "-U", $dbUser, "-d", $dbName)
    }

    if (-not $UseDocker) {
        $allArgs = $baseArgs + $ExtraArgs + $connArgs
        if ($FilePath) {
            $allArgs += @("-f", $FilePath)
        } elseif ($SqlCommand) {
            $allArgs += @("-c", $SqlCommand)
        }
        $output = & $PsqlBin @allArgs 2>&1
        if ($LASTEXITCODE -ne 0) {
            throw "psql failed ($LASTEXITCODE): $($output -join "`n")"
        }
        return ($output -join "`n").Trim()
    } else {
        $dockerArgs = @("run", "--rm")
        if ($env:PGPASSWORD) { $dockerArgs += @("-e", "PGPASSWORD=$($env:PGPASSWORD)") }
        if ($env:PGSSLMODE) { $dockerArgs += @("-e", "PGSSLMODE=$($env:PGSSLMODE)") }
        $dockerArgs += @("-v", "${MigrationsDir}:/migrations:ro", "postgres:18-alpine", "psql")
        $dockerArgs += $baseArgs + $ExtraArgs + $connArgs
        if ($FilePath) {
            $containerFile = "/migrations/$(Split-Path -Leaf $FilePath)"
            $dockerArgs += @("-f", $containerFile)
        } elseif ($SqlCommand) {
            $dockerArgs += @("-c", $SqlCommand)
        }
        $output = & docker @dockerArgs 2>&1
        if ($LASTEXITCODE -ne 0) {
            throw "docker psql failed ($LASTEXITCODE): $($output -join "`n")"
        }
        return ($output -join "`n").Trim()
    }
}

$createMetaSql = @"
CREATE TABLE IF NOT EXISTS schema_migrations (
    version VARCHAR(255) PRIMARY KEY,
    filename VARCHAR(255) NOT NULL,
    applied_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);
"@

Write-Host "Ensuring schema_migrations table exists..."
if (-not $DryRun) {
    Invoke-Psql -ExtraArgs @("-q") -SqlCommand $createMetaSql | Out-Null
}

$files = Get-ChildItem -Path $MigrationsDir -Filter "*_*.sql" -File |
    Where-Object { $_.Name -match '^(\d+)_.*\.sql$' } |
    Sort-Object { [int]($_.Name -split '_', 2)[0] }

if (-not $files) {
    Write-Host "No migration files found in $MigrationsDir"
    exit 0
}

$applied = 0
$skipped = 0

foreach ($file in $files) {
    $version = ($file.Name -split '_', 2)[0]
    $exists = ""
    if (-not $DryRun) {
        $exists = Invoke-Psql -ExtraArgs @("-t", "-A") -SqlCommand "SELECT 1 FROM schema_migrations WHERE version = '$version' LIMIT 1;"
    }

    if ($exists -eq "1") {
        Write-Host "[SKIP] $($file.Name) (version $version already applied)"
        $skipped++
        continue
    }

    if ($DryRun) {
        Write-Host "[DRY-RUN] Would apply $($file.Name) (version $version)"
        continue
    }

    Write-Host "[APPLY] $($file.Name) (version $version)..."
    Invoke-Psql -ExtraArgs @("--single-transaction", "-q") -FilePath $file.FullName | Out-Null
    Invoke-Psql -ExtraArgs @("-q") -SqlCommand "INSERT INTO schema_migrations (version, filename) VALUES ('$version', '$($file.Name)');" | Out-Null
    Write-Host "[OK] $($file.Name)"
    $applied++
}

Write-Host "Done. Applied: $applied, Skipped: $skipped."
