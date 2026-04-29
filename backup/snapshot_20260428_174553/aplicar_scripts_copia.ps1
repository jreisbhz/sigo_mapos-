param(
    [string]$ConfigPath = "$env:APPDATA\SIGO\config.ini",
    [string]$MysqlExePath = "",
    [switch]$ImportarFipeCsv,
    [switch]$SemSeed
)

$ErrorActionPreference = 'Stop'

function Get-IniValue {
    param(
        [string[]]$Lines,
        [string]$Key,
        [string]$Default = ''
    )

    foreach ($line in $Lines) {
        if ($line -match "^$([regex]::Escape($Key))=(.*)$") {
            return $matches[1].Trim()
        }
    }

    return $Default
}

function Find-MysqlClient {
    param([string]$PreferredPath)

    if ($PreferredPath -and (Test-Path $PreferredPath)) {
        return $PreferredPath
    }

    $cmd = Get-Command mysql,mariadb -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) {
        return $cmd.Source
    }

    $commonPaths = @(
        'C:\Program Files\MySQL',
        'C:\Program Files\MariaDB',
        'C:\Program Files (x86)\MySQL',
        'C:\Program Files (x86)\MariaDB',
        'C:\xampp\mysql\bin',
        'C:\wamp64\bin\mysql'
    )

    foreach ($base in $commonPaths) {
        if (Test-Path $base) {
            $found = Get-ChildItem -Path $base -Recurse -Include mysql.exe,mariadb.exe -File -ErrorAction SilentlyContinue |
                Select-Object -First 1
            if ($found) {
                return $found.FullName
            }
        }
    }

    throw 'Nao foi encontrado mysql.exe ou mariadb.exe. Informe -MysqlExePath manualmente.'
}

function Invoke-MysqlScript {
    param(
        [string]$MysqlExe,
        [string]$DbHost,
        [string]$Port,
        [string]$User,
        [string]$Password,
        [string]$Database,
        [string]$ScriptPath
    )

    if (-not (Test-Path $ScriptPath)) {
        throw "Script nao encontrado: $ScriptPath"
    }

    Write-Host "Executando: $ScriptPath"
    & $MysqlExe --host=$DbHost --port=$Port --user=$User --password=$Password --database=$Database --default-character-set=utf8mb4 --execute="source $ScriptPath"

    if ($LASTEXITCODE -ne 0) {
        throw "Falha ao executar: $ScriptPath"
    }
}

$workspaceRoot = Split-Path -Parent $PSScriptRoot

if (-not (Test-Path $ConfigPath)) {
    throw "Arquivo de configuracao nao encontrado: $ConfigPath"
}

$configLines = Get-Content -Path $ConfigPath -Encoding UTF8
$dbHost = Get-IniValue -Lines $configLines -Key 'Host' -Default '127.0.0.1'
$port = Get-IniValue -Lines $configLines -Key 'Porta' -Default '3306'
$database = Get-IniValue -Lines $configLines -Key 'Banco' -Default 'oficina_mecanica'
$user = Get-IniValue -Lines $configLines -Key 'Usuario' -Default 'root'
$password = Get-IniValue -Lines $configLines -Key 'Senha' -Default ''

$mysqlExe = Find-MysqlClient -PreferredPath $MysqlExePath

Write-Host "Cliente SQL: $mysqlExe"
Write-Host "Banco: $database em ${dbHost}:$port com usuario $user"

$scriptEstrutura = Join-Path $PSScriptRoot 'aplicar_atualizacoes_copia.sql'
$scriptSeed = Join-Path $PSScriptRoot 'seed_dados_ficticios_copia.sql'
$scriptImportFipe = Join-Path $PSScriptRoot 'import_fipe_veiculos_csv.sql'

Invoke-MysqlScript -MysqlExe $mysqlExe -DbHost $dbHost -Port $port -User $user -Password $password -Database $database -ScriptPath $scriptEstrutura

if (-not $SemSeed) {
    Invoke-MysqlScript -MysqlExe $mysqlExe -DbHost $dbHost -Port $port -User $user -Password $password -Database $database -ScriptPath $scriptSeed
}

if ($ImportarFipeCsv) {
    Invoke-MysqlScript -MysqlExe $mysqlExe -DbHost $dbHost -Port $port -User $user -Password $password -Database $database -ScriptPath $scriptImportFipe
}

Write-Host 'Processo concluido.'