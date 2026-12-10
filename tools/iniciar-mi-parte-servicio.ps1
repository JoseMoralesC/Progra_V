param(
    [Parameter(Mandatory=$true)][string]$Root,
    [Parameter(Mandatory=$true)][string]$Name,
    [Parameter(Mandatory=$true)][ValidateSet('java','dotnet','react')][string]$Kind,
    [Parameter(Mandatory=$true)][string]$Directory,
    [Parameter(Mandatory=$true)][int]$Port,
    [string]$Project
)
$ErrorActionPreference = 'Stop'
function Resolve-LaunchPath([string]$Value, [string]$Label) {
    if ([string]::IsNullOrWhiteSpace($Value) -or $Value -match '["\r\n]') {
        throw "La ruta de $Label está vacía o contiene comillas/saltos de línea."
    }
    try { return [IO.Path]::GetFullPath($Value.Trim()) }
    catch { throw "La ruta de $Label no es válida para Windows PowerShell 5.1: $($_.Exception.Message)" }
}
try {
    $Root = Resolve-LaunchPath $Root 'raíz del repositorio'
    $Directory = Resolve-LaunchPath $Directory 'carpeta del servicio'
    if ($Project) { $Project = Resolve-LaunchPath $Project 'proyecto .NET' }
} catch {
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'La ventana permanecerá abierta. Presione Enter para cerrarla.'
    Read-Host | Out-Null
    return
}
$Host.UI.RawUI.WindowTitle = "Nuevo Avatar - $Name - $Port"
Write-Host "=== Nuevo Avatar: $Name | puerto $Port ===" -ForegroundColor Cyan
Write-Host 'Esta ventana se mantiene abierta para poder revisar errores.'
try {
    if ($Kind -eq 'java') {
        & powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Root 'tools/ejecutar-servicio.ps1') -Servicio $Name
        $code = $LASTEXITCODE
    } elseif ($Kind -eq 'dotnet') {
        foreach ($line in Get-Content -LiteralPath (Join-Path $Root '.env')) {
            if ($line -match '^\s*(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*?)\s*$') {
                $key = $matches[1]
                $value = $matches[2]
                if ($value.Length -ge 2 -and (($value.StartsWith('"') -and $value.EndsWith('"')) -or ($value.StartsWith("'") -and $value.EndsWith("'")))) { $value = $value.Substring(1, $value.Length - 2) }
                if (![Environment]::GetEnvironmentVariable($key, 'Process')) { [Environment]::SetEnvironmentVariable($key, $value, 'Process') }
            }
        }
        if ($Name -ne 'Gateway') {
            $manifest = Get-Content -LiteralPath (Join-Path $Root 'tools/servicios.json') -Raw | ConvertFrom-Json
            $entry = $manifest | Where-Object { $_.name -eq $Name } | Select-Object -First 1
            if (!$entry) { throw 'Servicio no registrado en tools/servicios.json.' }
            $env:SERVICE_DB_NAME = [string]$entry.database
            if (!$env:DB_PORT) { $env:DB_PORT = '1433' }
            $userKey = 'SERVICE_DB_USER_' + $Name.ToUpperInvariant()
            $passwordKey = 'SERVICE_DB_PASSWORD_' + $Name.ToUpperInvariant()
            if (![Environment]::GetEnvironmentVariable($userKey, 'Process')) { [Environment]::SetEnvironmentVariable($userKey, $env:DB_USERNAME, 'Process') }
            if (![Environment]::GetEnvironmentVariable($passwordKey, 'Process')) { [Environment]::SetEnvironmentVariable($passwordKey, $env:DB_PASSWORD, 'Process') }
        }
        Set-Location -LiteralPath $Directory
        if (!$Project) { throw 'No se recibió la ruta del proyecto .NET.' }
        & dotnet run --no-build --no-restore --project $Project --configuration Debug --launch-profile http
        $code = $LASTEXITCODE
    } else {
        Set-Location -LiteralPath $Directory
        & npm.cmd run dev
        $code = $LASTEXITCODE
    }
    Write-Host "El proceso $Name terminó con código $code." -ForegroundColor Yellow
} catch {
    Write-Host "ERROR al iniciar $Name`: $($_.Exception.Message)" -ForegroundColor Red
}
Write-Host 'La ventana permanecerá disponible. Presione Enter para cerrarla.'
Read-Host | Out-Null
