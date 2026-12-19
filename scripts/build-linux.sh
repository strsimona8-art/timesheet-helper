#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
go version
go mod tidy
go fmt ./...
go vet ./...
go test ./...
mkdir -p dist
CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -trimpath -o dist/timesheet ./cmd/timesheet
echo 'Build: dist/timesheet (stage 0 API only)'
