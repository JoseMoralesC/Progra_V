# Nuevo Avatar - Iniciar los 15 microservicios pendientes, sin tocar los ya levantados.
# PowerShell 5.1. No modifica codigo ni bases de datos.
param(
    [string]$Raiz = 'C:\Users\ALEJANDRO\Documents\Progra_V\Progra_V',
    [switch]$CompilarFaltantes
)

$ErrorActionPreference = 'Stop'
$runner = Join-Path $Raiz 'tools\ejecutar-servicio.ps1'
$builder = Join-Path $Raiz 'tools\compilar-servicios.ps1'
if (-not (Test-Path -LiteralPath $runner)) { throw "No existe el ejecutor: $runner" }
if ($CompilarFaltantes -and -not (Test-Path -LiteralPath $builder)) { throw "No existe el compilador: $builder" }

# Estos siete servicios ya se verificaron en la sesion anterior:
# Usuario, Bitacora, Parametro, Autenticacion, Rol, Modulo y Expediente.
# El script tampoco reinicia servicios que ya ocupen su puerto.
$pendientes = @(
    @{ Nombre = 'Direccion'; Puerto = 5227; Java = $false },
    @{ Nombre = 'Institucion'; Puerto = 8086; Java = $true },
    @{ Nombre = 'Periodo'; Puerto = 5262; Java = $false },
    @{ Nombre = 'Profesor'; Puerto = 8087; Java = $true },
    @{ Nombre = 'Carrera'; Puerto = 8088; Java = $true },
    @{ Nombre = 'Curso'; Puerto = 5255; Java = $false },
    @{ Nombre = 'Grupo'; Puerto = 5256; Java = $false },
    @{ Nombre = 'Prematricula'; Puerto = 8089; Java = $true },
    @{ Nombre = 'Matricula'; Puerto = 8085; Java = $true },
    @{ Nombre = 'ListadoEstudiantes'; Puerto = 8091; Java = $true },
    @{ Nombre = 'HistorialAcademico'; Puerto = 8090; Java = $true },
    @{ Nombre = 'Notas'; Puerto = 8092; Java = $true },
    @{ Nombre = 'Factura'; Puerto = 8093; Java = $true },
    @{ Nombre = 'Pago'; Puerto = 8094; Java = $true },
    @{ Nombre = 'Notificacion'; Puerto = 8095; Java = $true }
)

function Puerto-Ocupado([int]$puerto) {
    return [bool](Get-NetTCPConnection -LocalPort $puerto -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1)
}

Write-Host "Raiz: $Raiz" -ForegroundColor Cyan
Write-Host 'No se reiniciaran los servicios que ya estan escuchando.' -ForegroundColor Cyan
if ($CompilarFaltantes) {
    Write-Host 'Se compilaran localmente los JAR ausentes (sin ejecutar pruebas).' -ForegroundColor Yellow
}

foreach ($servicio in $pendientes) {
    $nombre = $servicio.Nombre
    $puerto = $servicio.Puerto
    if (Puerto-Ocupado $puerto) {
        Write-Host "[OMITIDO] $nombre :$puerto - puerto ocupado (verificar salud por separado)" -ForegroundColor Yellow
        continue
    }

    if ($servicio.Java) {
        $target = Join-Path (Join-Path $Raiz "microservicios/NuevoAvatar.$nombre") 'target'
        $jar = @(Get-ChildItem -LiteralPath $target -Filter '*.jar' -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notmatch '(original|sources|javadoc)' })
        if ($jar.Count -eq 0) {
            if (-not $CompilarFaltantes) {
                Write-Host "[PENDIENTE] $nombre :$puerto - falta JAR; vuelve a ejecutar con -CompilarFaltantes" -ForegroundColor Yellow
                continue
            }
            Write-Host "[COMPILANDO] $nombre" -ForegroundColor Cyan
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $builder -Servicio $nombre
            if ($LASTEXITCODE -ne 0) {
                Write-Warning "Compilacion fallida para $nombre. No se inicia."
                continue
            }
        }
    }

    # Cada servicio usa el ejecutor oficial, que prepara la BD segun servicios.json.
    # No limpiamos el entorno del proceso principal: una ventana nueva hereda su entorno;
    # el runner aplica .env y SERVICE_DB_NAME. Revisar /interno/estado despues.
    $comando = "& '$($runner.Replace("'", "''"))' -Servicio '$nombre'"
    Start-Process -FilePath 'powershell.exe' -WorkingDirectory $Raiz -ArgumentList @(
        '-NoExit', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', $comando
    ) | Out-Null
    Write-Host "[LANZADO] $nombre :$puerto (ventana independiente)" -ForegroundColor Green
    Start-Sleep -Seconds 2
}
Write-Host ''
Write-Host 'Finalizado el lanzamiento. IMPORTANTE: lanzado no significa sano.' -ForegroundColor Cyan
Write-Host 'Revisa los errores en cada ventana y valida /interno/estado y su base correspondiente.' -ForegroundColor Cyan
Write-Host 'Gateway (5080) y React (4175) se mantienen como estaban.' -ForegroundColor Cyan
