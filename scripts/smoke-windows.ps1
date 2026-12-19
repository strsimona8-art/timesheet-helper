param(
    [Parameter(Mandatory = $true)]
    [string]$ExePath
)
$ErrorActionPreference = 'Stop'
$exe = (Resolve-Path $ExePath).Path
$testDir = Join-Path ([System.IO.Path]::GetTempPath()) ("timesheet-smoke-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $testDir | Out-Null
$process = $null
$listener = $null
try {
    # Use a free loopback port and a new disposable DB.
    $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
    $listener.Start()
    $port = ([System.Net.IPEndPoint]$listener.LocalEndpoint).Port
    $listener.Stop()
    $listener = $null
    $config = Join-Path $testDir "config.json"
    @{
        listen_address = "127.0.0.1:$port"
        data_dir = "data"
        backup_dir = "backups"
        templates_dir = "templates"
        logs_dir = "logs"
        timezone = "Europe/Chisinau"
        backup_retention_days = 30
    } | ConvertTo-Json | Set-Content -Path $config -Encoding utf8NoBOM

    $stdout = Join-Path $testDir "stdout.txt"
    $stderr = Join-Path $testDir "stderr.txt"
    $arguments = @("-config", ('"{0}"' -f $config))
    $process = Start-Process -FilePath $exe -ArgumentList $arguments -WorkingDirectory $testDir -RedirectStandardOutput $stdout -RedirectStandardError $stderr -NoNewWindow -PassThru

    $base = "http://127.0.0.1:$port/api/v1"
    $ready = $false
    for ($i = 0; $i -lt 30; $i++) {
        $process.Refresh()
        if ($process.HasExited) { throw "Executable exited before readiness: $($process.ExitCode)" }
        try {
            $health = Invoke-RestMethod "$base/health" -TimeoutSec 2
            $check = Invoke-RestMethod "$base/ready" -TimeoutSec 2
            if ($health.data.status -eq "ok" -and $check.data.status -eq "ready") {
                $ready = $true
                break
            }
        } catch {
            # Service may still be starting. Retry on the disposable runner.
        }
        Start-Sleep -Seconds 1
    }
    if (-not $ready) { throw "The local API did not become ready" }
    $version = Invoke-RestMethod "$base/version" -TimeoutSec 2
    if ([string]::IsNullOrWhiteSpace($version.data.version)) { throw "Missing version" }
    $dbPath = Join-Path $testDir "data/timesheet.db"
    if (-not (Test-Path -LiteralPath $dbPath -PathType Leaf)) { throw "SQLite DB was not created" }
    if ((Get-Item -LiteralPath $dbPath).Length -eq 0) { throw "SQLite file is empty" }
    Write-Host "PASS: health, ready, version and SQLite creation ($($version.data.version))"
} finally {
    if ($null -ne $listener) { $listener.Stop() }
    if ($null -ne $process) {
        $process.Refresh()
        if (-not $process.HasExited) {
            # Only the disposable smoke-test process is stopped here.
            Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue
        }
        $null = $process.WaitForExit(5000)
    }
    if (Test-Path (Join-Path $testDir "stderr.txt")) {
        Get-Content (Join-Path $testDir "stderr.txt")
    }
    Remove-Item -LiteralPath $testDir -Recurse -Force -ErrorAction SilentlyContinue
}
