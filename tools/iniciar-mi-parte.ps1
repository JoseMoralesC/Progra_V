$ErrorActionPreference = 'Stop'
try {
    if ([string]::IsNullOrWhiteSpace($PSScriptRoot) -or $PSScriptRoot -match '["\r\n]') {
        throw 'La ubicación del archivo de arranque está vacía o contiene comillas/saltos de línea.'
    }
    $scriptDirectory = [IO.Path]::GetFullPath($PSScriptRoot)
    $Root = [IO.Path]::GetFullPath((Join-Path $scriptDirectory '..'))
    if (!(Test-Path -LiteralPath $Root -PathType Container)) { throw 'La carpeta raíz calculada no existe.' }
} catch {
    Write-Host "ERROR: No se pudo resolver una ruta válida para la raíz del repositorio desde el script. $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
$tools = Join-Path $Root 'tools'
$manifestPath = Join-Path $tools 'servicios.json'
$envPath = Join-Path $Root '.env'

function Stop-Startup([string]$Message) {
    Write-Host "ERROR: $Message" -ForegroundColor Red
    exit 1
}

function Read-EnvFile([string]$Path) {
    $values = @{}
    if (!(Test-Path -LiteralPath $Path -PathType Leaf)) { return $values }
    foreach ($line in Get-Content -LiteralPath $Path) {
        if ($line -match '^\s*(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*?)\s*$') {
            $value = $matches[2]
            if ($value.Length -ge 2 -and (($value.StartsWith('"') -and $value.EndsWith('"')) -or ($value.StartsWith("'") -and $value.EndsWith("'")))) {
                $value = $value.Substring(1, $value.Length - 2)
            }
            $values[$matches[1]] = $value
        }
    }
    return $values
}

function Test-TcpPort([string]$HostName, [int]$Port, [int]$TimeoutMs = 1200) {
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $task = $client.BeginConnect($HostName, $Port, $null, $null)
        if (!$task.AsyncWaitHandle.WaitOne($TimeoutMs, $false)) { return $false }
        $client.EndConnect($task)
        return $client.Connected
    } catch { return $false }
    finally { $client.Close() }
}

function Test-Command([string]$Name) {
    return [bool](Get-Command $Name -ErrorAction SilentlyContinue)
}

function Get-Entry([string]$Name) {
    $entriesFound = @($manifest | Where-Object { [string]$_.name -eq $Name })
    if ($entriesFound.Count -ne 1) { Stop-Startup "El manifiesto debe contener exactamente una entrada para el servicio $Name." }
    return $entriesFound[0]
}

function Test-ServiceArtifacts([Parameter(Mandatory=$true)][pscustomobject]$Entry) {
    $dir = Join-Path $Root ('microservicios/NuevoAvatar.' + $Entry.name)
    if (!(Test-Path -LiteralPath $dir -PathType Container)) { Stop-Startup "No existe la carpeta NuevoAvatar.$($Entry.name)." }
    if ($Entry.kind -eq 'java') {
        $jars = @(Get-ChildItem -LiteralPath (Join-Path $dir 'target') -Filter '*.jar' -ErrorAction SilentlyContinue)
        if ($jars.Count -ne 1) { Stop-Startup "NuevoAvatar.$($Entry.name) necesita exactamente un JAR ya compilado en target; no se compilará automáticamente." }
        if (!(Test-Path -LiteralPath (Join-Path $dir 'mvnw.cmd') -PathType Leaf)) { Stop-Startup "Falta Maven Wrapper en NuevoAvatar.$($Entry.name)." }
    } else {
        $projects = @(Get-ChildItem -LiteralPath $dir -Filter '*.csproj' -File -ErrorAction SilentlyContinue)
        if ($projects.Count -ne 1) { Stop-Startup "No se encontró un único proyecto .NET en NuevoAvatar.$($Entry.name)." }
        $output = Join-Path $dir 'bin/Debug/net8.0'
        if (!(Test-Path -LiteralPath $output -PathType Container)) { Stop-Startup "Falta la salida precompilada net8.0 de NuevoAvatar.$($Entry.name); no se ejecutará build/restore." }
        $assembly = Join-Path $output ($projects[0].BaseName + '.dll')
        if (!(Test-Path -LiteralPath $assembly -PathType Leaf)) { Stop-Startup "Falta el artefacto .NET compilado requerido: $assembly" }
        $runtimeConfig = Join-Path $output ($projects[0].BaseName + '.runtimeconfig.json')
        if (!(Test-Path -LiteralPath $runtimeConfig -PathType Leaf)) { Stop-Startup "Falta el runtimeconfig del servicio: $runtimeConfig" }
    }
}

function Wait-ServicePort([int]$Port, [string]$Name, [int]$Seconds = 75) {
    for ($i = 0; $i -lt $Seconds; $i++) {
        if (Test-TcpPort '127.0.0.1' $Port 700) { return $true }
        Start-Sleep -Seconds 1
    }
    Write-Host "AVISO: $Name no abrió el puerto $Port en ${Seconds}s. Su ventana queda abierta para revisar el error; se pausa el arranque de dependientes." -ForegroundColor Yellow
    return $false
}

if (!(Test-Path -LiteralPath $manifestPath -PathType Leaf)) { Stop-Startup 'Falta tools/servicios.json.' }
if (!(Test-Path -LiteralPath $envPath -PathType Leaf)) { Stop-Startup 'Falta .env. Configure el archivo local sin compartir sus credenciales.' }
$manifest = @(Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json)
$envValues = Read-EnvFile $envPath

foreach ($required in @('DB_HOST', 'DB_NAME', 'DB_USERNAME', 'DB_PASSWORD', 'SERVICES_INTERNAL_KEY')) {
    $value = [Environment]::GetEnvironmentVariable($required, 'Process')
    if (!$value) { $value = $envValues[$required] }
    if (!$value) { Stop-Startup "Falta configurar $required en .env o en el entorno. No se mostrarán valores secretos." }
}
$internalKey = [Environment]::GetEnvironmentVariable('SERVICES_INTERNAL_KEY', 'Process')
if (!$internalKey) { $internalKey = $envValues['SERVICES_INTERNAL_KEY'] }
if ($internalKey.Length -lt 32) { Stop-Startup 'SERVICES_INTERNAL_KEY debe tener al menos 32 caracteres.' }

$dbHost = [Environment]::GetEnvironmentVariable('DB_HOST', 'Process')
if (!$dbHost) { $dbHost = $envValues['DB_HOST'] }
$dbPortText = [Environment]::GetEnvironmentVariable('DB_PORT', 'Process')
if (!$dbPortText) { $dbPortText = $envValues['DB_PORT'] }
if (!$dbPortText) { $dbPortText = '1433' }
$dbPort = 0
if (![int]::TryParse([string]$dbPortText, [ref]$dbPort) -or $dbPort -lt 1 -or $dbPort -gt 65535) { Stop-Startup 'DB_PORT debe ser un puerto TCP válido.' }
if (!(Test-TcpPort ([string]$dbHost) $dbPort 2000)) { Stop-Startup "SQL Server no responde en el host/puerto configurado. Se verificó TCP solamente; no se intentó iniciar ni modificar SQL Server." }
Write-Host 'SQL Server: puerto TCP accesible; no se validó inicio de sesión ni existencia de bases.' -ForegroundColor Green

if (!(Test-Command 'java')) { Stop-Startup 'No se encontró Java en PATH.' }
if (!(Test-Command 'python')) { Stop-Startup 'No se encontró Python en PATH; el ejecutor Java existente lo utiliza para validar JARs.' }
if (!(Test-Command 'dotnet')) { Stop-Startup 'No se encontró .NET SDK en PATH.' }
$sdkList = (& dotnet --list-sdks 2>$null | Out-String)
$sdkMatches = [regex]::Matches($sdkList, '(?m)^\s*(\d+)\.\d+\.\d+')
$hasCompatibleSdk = $false
foreach ($sdkMatch in $sdkMatches) {
    if ([int]$sdkMatch.Groups[1].Value -ge 8) { $hasCompatibleSdk = $true; break }
}
if (!$hasCompatibleSdk) { Stop-Startup 'Se requiere un SDK .NET 8 o superior compatible con los proyectos net8.0. No se exige una versión exacta.' }
$runtimeList = (& dotnet --list-runtimes 2>$null | Out-String)
if ($runtimeList -notmatch '(?m)^Microsoft\.NETCore\.App\s+8\.') { Stop-Startup 'Falta Microsoft.NETCore.App 8.x, requerido por las salidas net8.0.' }
if ($runtimeList -notmatch '(?m)^Microsoft\.AspNetCore\.App\s+8\.') { Stop-Startup 'Falta Microsoft.AspNetCore.App 8.x, requerido por los microservicios ASP.NET Core net8.0.' }
if (!(Test-Command 'node')) { Stop-Startup 'No se encontró Node.js en PATH.' }
if (!(Test-Command 'npm.cmd')) { Stop-Startup 'No se encontró npm en PATH.' }
$reactDir = Join-Path $Root 'web/NuevoAvatar.Estudiante.React'
if (!(Test-Path -LiteralPath (Join-Path $reactDir 'node_modules/vite/bin/vite.js') -PathType Leaf)) { Stop-Startup 'No están disponibles las dependencias locales de React/Vite. No se instalarán paquetes automáticamente.' }

[string[]]$serviceNames = @('Bitacora','Rol','Parametro','Modulo','Direccion','Carrera','Curso','Periodo','Institucion','Usuario','Autenticacion','Expediente','Prematricula')
$selected = New-Object 'System.Collections.Generic.List[object]'
foreach ($name in $serviceNames) {
    $entry = Get-Entry $name
    if (!$entry) { Stop-Startup "El servicio $name no está registrado en tools/servicios.json." }
    Test-ServiceArtifacts $entry
    $selected.Add($entry)
}
$gatewayDir = Join-Path $Root 'NuevoAvatar.Gateway'
$gatewayProject = @(Get-ChildItem -LiteralPath $gatewayDir -Filter '*.csproj' -File -ErrorAction SilentlyContinue)
if ($gatewayProject.Count -ne 1) { Stop-Startup 'Gateway requiere un único proyecto .NET.' }
$gatewayOutput = Join-Path $gatewayDir 'bin/Debug/net8.0'
if (!(Test-Path -LiteralPath $gatewayOutput -PathType Container)) { Stop-Startup 'Falta la salida precompilada net8.0 de Gateway; no se ejecutará build/restore.' }
$gatewayAssembly = Join-Path $gatewayOutput ($gatewayProject[0].BaseName + '.dll')
if (!(Test-Path -LiteralPath $gatewayAssembly -PathType Leaf)) { Stop-Startup "Falta el artefacto .NET compilado requerido: $gatewayAssembly" }
if (!(Test-Path -LiteralPath (Join-Path $gatewayOutput ($gatewayProject[0].BaseName + '.runtimeconfig.json')) -PathType Leaf)) { Stop-Startup 'Falta el runtimeconfig precompilado de Gateway.' }
if (!(Test-Path -LiteralPath (Join-Path $reactDir 'package.json') -PathType Leaf)) { Stop-Startup 'Falta el package.json de React.' }

$apps = @()
foreach ($entry in $selected.ToArray()) { $apps += [pscustomobject]@{Name=[string]$entry.name; Port=[int]$entry.port; Kind=[string]$entry.kind; Directory=(Join-Path $Root ('microservicios/NuevoAvatar.' + [string]$entry.name)); Project=$null} }
$apps += [pscustomobject]@{Name='Gateway'; Port=5080; Kind='dotnet'; Directory=$gatewayDir; Project=$gatewayProject[0].FullName}
$apps += [pscustomobject]@{Name='React estudiante'; Port=4175; Kind='react'; Directory=$reactDir; Project=$null}

$occupied = @{}
foreach ($app in $apps) {
    if (Test-TcpPort '127.0.0.1' $app.Port) {
        Write-Host "PUERTO OCUPADO: $($app.Name) ($($app.Port)); podría ser un servicio ya iniciado. No se asume quién lo usa y no se lanza una segunda instancia." -ForegroundColor Yellow
        $occupied[$app.Name] = $true
    }
}

Write-Host 'Preflight completado. Se iniciarán procesos en ventanas independientes; no se ejecuta build, restore, migración ni instalación.' -ForegroundColor Cyan
$worker = Join-Path $tools 'iniciar-mi-parte-servicio.ps1'
$powershell = Join-Path $PSHOME 'powershell.exe'
foreach ($app in $apps) {
    if ($occupied.ContainsKey($app.Name)) { continue }
    $args = @('-NoLogo','-NoProfile','-NoExit','-ExecutionPolicy','Bypass','-File', ('"' + $worker + '"'), '-Root', ('"' + $Root + '"'), '-Name', ('"' + $app.Name + '"'), '-Kind', $app.Kind, '-Directory', ('"' + $app.Directory + '"'), '-Port', [string]$app.Port)
    if ($app.Project) { $args += @('-Project', ('"' + $app.Project + '"')) }
    $null = Start-Process -FilePath $powershell -ArgumentList $args -WorkingDirectory $app.Directory -PassThru
    Write-Host "Iniciando $($app.Name) en puerto $($app.Port)..."
    if (!(Wait-ServicePort $app.Port $app.Name)) { Stop-Startup 'Arranque detenido tras no detectar el puerto del servicio. Las ventanas ya abiertas se mantienen.' }
}
Write-Host 'Lanzamiento solicitado. Revise las ventanas individuales; un puerto abierto solo confirma escucha TCP, no la salud funcional del servicio.' -ForegroundColor Green
Write-Host 'React: http://localhost:4175 | Gateway: http://localhost:5080'
exit 0
