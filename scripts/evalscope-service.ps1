param(
    [Parameter(Position = 0)]
    [ValidateSet('start', 'stop', 'status', 'restart', 'help')]
    [string]$Action = 'help',
    [ValidateRange(1, 65535)]
    [int]$Port = 9000,
    [string]$Outputs,
    [string]$Venv
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$runtime = Join-Path $root '.cache\evalscope-service'
$stateFile = Join-Path $runtime 'service.json'
$stdout = Join-Path $runtime 'stdout.log'
$stderr = Join-Path $runtime 'stderr.log'

function Get-ManagedProcess($record) {
    $process = Get-Process -Id $record.pid -ErrorAction SilentlyContinue
    if (-not $process) { return }
    # A virtual-environment python.exe re-executes the base interpreter, so the
    # process path changes after launch. Match on start time plus a python image.
    if ($process.StartTime.ToFileTimeUtc().ToString() -ne $record.started) { return }
    if ($process.Path -and [IO.Path]::GetFileName($process.Path) -notlike 'python*') { return }
    return $process
}

function Test-Health([int]$servicePort) {
    try {
        $health = Invoke-RestMethod "http://127.0.0.1:$servicePort/health" -TimeoutSec 2
        return ($health.status -eq 'ok' -and $health.service -eq 'evalscope')
    } catch {
        return $false
    }
}

function Show-Status($record) {
    $url = "http://127.0.0.1:$($record.port)"
    if (Test-Health $record.port) {
        Write-Output "Running (PID $($record.pid)): $url/dashboard"
    } else {
        throw "PID $($record.pid) is running but $url/health is not ready. See $stderr"
    }
}

function Stop-ServiceTree($process) {
    & taskkill.exe /PID $process.Id /T /F | Out-Null
    if ($LASTEXITCODE -ne 0 -and -not $process.HasExited) {
        throw "Could not stop managed PID $($process.Id)."
    }
    if (-not $process.WaitForExit(5000)) { throw "PID $($process.Id) is still running." }
}

if ($Action -eq 'help') {
    Write-Output 'Usage: service.bat start|restart [-Port 9000] [-Outputs DIRECTORY] [-Venv DIRECTORY]'
    Write-Output '       service.bat stop|status|help'
    exit 0
}

$lock = $null
Push-Location -LiteralPath $root
try {
    $null = [IO.Directory]::CreateDirectory($runtime)
    try {
        $lock = [IO.File]::Open((Join-Path $runtime 'control.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
    } catch [IO.IOException] {
        throw "Another service command is active or the lock file is inaccessible: $runtime"
    }

    $record = $null
    $managed = $null
    if (Test-Path -LiteralPath $stateFile) {
        $record = Get-Content -LiteralPath $stateFile -Raw -Encoding UTF8 | ConvertFrom-Json
        $managed = Get-ManagedProcess $record
        if (-not $managed) { Remove-Item -LiteralPath $stateFile }
    }

    if ($Action -eq 'status' -or $Action -eq 'stop') {
        if (-not $managed) {
            Write-Output 'Stopped (no managed service).'
        } elseif ($Action -eq 'status') {
            Show-Status $record
        } else {
            Stop-ServiceTree $managed
            Remove-Item -LiteralPath $stateFile
            Write-Output "Stopped PID $($managed.Id)."
        }
        exit 0
    }

    if ($managed -and $Action -eq 'start') {
        Show-Status $record
        exit 0
    }
    if ($managed) {
        if (-not $PSBoundParameters.ContainsKey('Port')) { $Port = $record.port }
        if (-not $PSBoundParameters.ContainsKey('Outputs')) { $Outputs = $record.outputs }
        if (-not $PSBoundParameters.ContainsKey('Venv')) { $Venv = $record.venv }
    }
    if (-not $Venv) {
        $Venv = '.venv'
        if (-not (Test-Path '.venv\Scripts\evalscope.exe') -and (Test-Path '.venv-web\Scripts\evalscope.exe')) {
            $Venv = '.venv-web'
        }
    }
    $Venv = (Resolve-Path -LiteralPath $Venv).ProviderPath
    $python = Join-Path $Venv 'Scripts\python.exe'
    if (-not (Test-Path -LiteralPath $python -PathType Leaf) -or
        -not (Test-Path -LiteralPath (Join-Path $Venv 'Scripts\evalscope.exe') -PathType Leaf)) {
        throw "EvalScope is missing in $Venv. See README_RUN.md to install .[service]."
    }
    if (-not (Test-Path -LiteralPath 'evalscope\web\dist\index.html' -PathType Leaf)) {
        throw 'Web UI is missing. Build evalscope/web as described in README_RUN.md.'
    }
    $cliArgs = @('-X', 'utf8', '-u', '-m', 'evalscope.cli.cli', 'service', '--host', '127.0.0.1', '--port', $Port)
    if ($Outputs) {
        if (-not (Test-Path -LiteralPath $Outputs -PathType Container)) { throw "Missing outputs directory: $Outputs" }
        $Outputs = (Get-Item -LiteralPath $Outputs).FullName
        # Windows doubles trailing backslashes before a closing quote.
        $quotedOutputs = '"' + ($Outputs -replace '(\\+)$', '$1$1') + '"'
        $cliArgs += @('--outputs', $quotedOutputs)
    }
    if (-not $managed -or $record.port -ne $Port) {
        $probe = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, $Port)
        try {
            $probe.ExclusiveAddressUse = $true
            $probe.Start()
        } catch {
            throw "Port $Port is unavailable. Choose another with -Port."
        } finally { $probe.Stop() }
    }
    if ($managed) {
        Stop-ServiceTree $managed
        Remove-Item -LiteralPath $stateFile
    }

    # Detach the service from the caller's pipes: a redirected stdin keeps the
    # launching shell (or a captured pipeline) from waiting for the service to exit.
    $stdin = Join-Path $runtime 'stdin.nul'
    if (-not (Test-Path -LiteralPath $stdin)) { $null = New-Item -ItemType File -Path $stdin }
    $process = Start-Process -FilePath $python -ArgumentList $cliArgs -WorkingDirectory $root -WindowStyle Hidden `
        -RedirectStandardInput $stdin -RedirectStandardOutput $stdout -RedirectStandardError $stderr -PassThru
    try {
        $record = [ordered]@{
            pid = $process.Id
            started = $process.StartTime.ToFileTimeUtc().ToString()
            executable = $process.Path
            port = $Port
            venv = $Venv
            outputs = $Outputs
        }
        $record | ConvertTo-Json | Set-Content -LiteralPath "$stateFile.tmp" -Encoding UTF8
        [IO.File]::Move("$stateFile.tmp", $stateFile)
    } catch {
        if (-not $process.HasExited) { Stop-ServiceTree $process }
        throw
    }

    $timer = [Diagnostics.Stopwatch]::StartNew()
    do {
        if ($process.HasExited) {
            Remove-Item -LiteralPath $stateFile
            throw "Service exited ($($process.ExitCode)). See $stderr"
        }
        if (Test-Health $Port) {
            Write-Output "Running (PID $($process.Id)): http://127.0.0.1:$Port/dashboard"
            exit 0
        }
        Start-Sleep -Milliseconds 500
    } while ($timer.Elapsed.TotalSeconds -lt 240)
    Write-Output "Still starting after 240s. Run service.bat status to recheck, or service.bat stop. See $stderr"
    exit 1
} catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 1
} finally {
    if ($lock) { $lock.Dispose() }
    Pop-Location
}
