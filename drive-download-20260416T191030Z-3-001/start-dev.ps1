$ErrorActionPreference = "Stop"

$projectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$mysqlBaseDir = "C:\Program Files\MySQL\MySQL Server 8.4"
$mysqldExe = Join-Path $mysqlBaseDir "bin\mysqld.exe"
$mysqlRoot = Join-Path $projectRoot "target\mysql-local"
$mysqlDataDir = Join-Path $mysqlRoot "data"
$mysqlLogsDir = Join-Path $mysqlRoot "logs"
$mysqlInitLog = Join-Path $mysqlLogsDir "mysql-init.err"
$mysqlRunLog = Join-Path $mysqlLogsDir "mysql-run.log"
$mysqlRunErr = Join-Path $mysqlLogsDir "mysql-run.err"
$backendLog = Join-Path $projectRoot "target\frontend-connect.log"
$mysqlClientExe = Join-Path $mysqlBaseDir "bin\mysql.exe"

New-Item -ItemType Directory -Force -Path $mysqlDataDir | Out-Null
New-Item -ItemType Directory -Force -Path $mysqlLogsDir | Out-Null

if (-not (Test-Path (Join-Path $mysqlDataDir "auto.cnf"))) {
    & $mysqldExe `
        --initialize-insecure `
        --basedir=$mysqlBaseDir.Replace("\", "/") `
        --datadir=$mysqlDataDir.Replace("\", "/") `
        --log-error=$mysqlInitLog.Replace("\", "/")
}

$mysqlReady = $false
try {
    $mysqlReady = (Test-NetConnection -ComputerName localhost -Port 3306 -WarningAction SilentlyContinue).TcpTestSucceeded
} catch {
    $mysqlReady = $false
}

if (-not $mysqlReady) {
    Start-Process -FilePath "powershell.exe" `
        -ArgumentList "-NoProfile", "-Command", "Set-Location '$projectRoot'; & '$mysqldExe' --basedir='$($mysqlBaseDir.Replace("\", "/"))' --datadir='$($mysqlDataDir.Replace("\", "/"))' --port=3306 --bind-address=127.0.0.1 --mysqlx=0 --log-error='$($mysqlRunErr.Replace("\", "/"))' --console *> '$mysqlRunLog'" `
        -WindowStyle Hidden

    for ($i = 0; $i -lt 20; $i++) {
        Start-Sleep -Seconds 1
        try {
            if ((Test-NetConnection -ComputerName localhost -Port 3306 -WarningAction SilentlyContinue).TcpTestSucceeded) {
                $mysqlReady = $true
                break
            }
        } catch {
        }
    }
}

if (-not $mysqlReady) {
    throw "MySQL local no quedo disponible en el puerto 3306."
}

$seedSql = @"
CREATE DATABASE IF NOT EXISTS gestion_salas;
USE gestion_salas;
INSERT INTO usuario (nombre, correo, password, rol, id_facultad)
SELECT 'Secretaria Ingenieria', 'secretaria.ingenieria@uao.edu.co', 'ClaveSegura1!', 'SECRETARIA', 1
WHERE NOT EXISTS (
    SELECT 1 FROM usuario WHERE correo = 'secretaria.ingenieria@uao.edu.co'
);
INSERT INTO usuario (nombre, correo, password, rol, id_facultad)
SELECT 'Docente Ingenieria', 'docente.ingenieria@uao.edu.co', 'ClaveSegura1!', 'DOCENTE', 1
WHERE NOT EXISTS (
    SELECT 1 FROM usuario WHERE correo = 'docente.ingenieria@uao.edu.co'
);
"@

& $mysqlClientExe -h 127.0.0.1 -P 3306 -u root -e $seedSql | Out-Null

$backendReady = $false
try {
    $response = Invoke-WebRequest -Uri "http://localhost:8080/api/salas" -Method Get -Headers @{ "X-Facultad-Id" = "1"; "X-Rol" = "SECRETARIA" } -UseBasicParsing
    $backendReady = $response.StatusCode -eq 200
} catch {
    $backendReady = $false
}

if (-not $backendReady) {
    Start-Process -FilePath "powershell.exe" `
        -ArgumentList "-NoProfile", "-Command", "Set-Location '$projectRoot'; .\mvnw.cmd spring-boot:run *> '$backendLog'" `
        -WindowStyle Hidden

    for ($i = 0; $i -lt 30; $i++) {
        Start-Sleep -Seconds 1
        try {
            $response = Invoke-WebRequest -Uri "http://localhost:8080/api/salas" -Method Get -Headers @{ "X-Facultad-Id" = "1"; "X-Rol" = "SECRETARIA" } -UseBasicParsing
            if ($response.StatusCode -eq 200) {
                $backendReady = $true
                break
            }
        } catch {
        }
    }
}

if (-not $backendReady) {
    throw "El backend no quedo disponible en http://localhost:8080."
}

Write-Output "Backend listo en http://localhost:8080"
