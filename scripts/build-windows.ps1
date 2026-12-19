$ErrorActionPreference = 'Stop'
function Go-Run {
    & go @args
    if ($LASTEXITCODE -ne 0) { throw "Go command failed with exit code $LASTEXITCODE" }
}
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    Go-Run version
    # The first build needs Go module downloads. Running the compiled program does not.
    Go-Run mod tidy
    Go-Run fmt ./...
    Go-Run vet ./...
    Go-Run test ./...
    New-Item -ItemType Directory -Force dist | Out-Null
    $oldCGO = $env:CGO_ENABLED
    $oldOS = $env:GOOS
    $oldArch = $env:GOARCH
    try {
        $env:CGO_ENABLED = '0'
        $env:GOOS = 'windows'
        $env:GOARCH = 'amd64'
        Go-Run build -trimpath -o dist/timesheet.exe ./cmd/timesheet
    } finally {
        $env:CGO_ENABLED = $oldCGO
        $env:GOOS = $oldOS
        $env:GOARCH = $oldArch
    }
    Write-Host "Build: dist/timesheet.exe (stage 0 API only)"
} finally { Pop-Location }
