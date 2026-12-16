<#
.SYNOPSIS
    Installe le dock façon macOS (mod Windhawk « MacOS Style Dock » corrigé pour Windows 11 26H2).
.DESCRIPTION
    Compile la source du dossier mod\ avec le compilateur fourni par Windhawk, puis
    enregistre le mod et les réglages de config\settings.json dans Windhawk.
    Une configuration existante du mod est sauvegardée dans sauvegardes\ avant d'être remplacée.
.PARAMETER DryRun
    Vérifie les prérequis et compile le mod, sans rien installer ni modifier.
#>
[CmdletBinding()]
param(
    [switch]$DryRun,
    [string]$WindhawkPath = "$env:ProgramFiles\Windhawk"
)
$ErrorActionPreference = 'Stop'

$id      = 'macos-style-dock'
$version = '1.2.7'
$source  = Join-Path $PSScriptRoot "mod\$id.wh.cpp"
$config  = Join-Path $PSScriptRoot 'config\settings.json'
$engine  = 'HKLM:\SOFTWARE\Windhawk\Engine'
$data    = "$env:ProgramData\Windhawk"
$testedBuild = 26300

function Test-Admin {
    $me = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-ShellId {
    # La plus ancienne instance est le bureau ; les autres sont des fenêtres de dossiers.
    (Get-Process explorer -ErrorAction SilentlyContinue | Sort-Object StartTime | Select-Object -First 1).Id
}

function Build-Mod([string]$OutFile) {
    $compiler = Join-Path $WindhawkPath 'Compiler\bin\clang++.exe'
    $lib = Get-ChildItem (Join-Path $WindhawkPath 'Engine\*\64\windhawk.lib') -ErrorAction SilentlyContinue |
        Sort-Object { [version]$_.Directory.Parent.Name } | Select-Object -Last 1
    if (-not (Test-Path $compiler) -or -not $lib) {
        throw "Compilateur de Windhawk introuvable dans $WindhawkPath. Utilise la version installée de Windhawk, pas la version portable."
    }
    # Un en-tête plutôt que des -D : les guillemets passent mal entre PowerShell 5.1 et clang.
    $defines = [IO.Path]::ChangeExtension($OutFile, '.h')
    [IO.File]::WriteAllText($defines, "#define WH_MOD`n#define WH_MOD_ID L`"$id`"`n#define WH_MOD_VERSION L`"$version`"`n")
    $arguments = @(
        '-std=c++23', '-O2', '-shared', '-DUNICODE', '-D_UNICODE',
        '-DWINVER=0x0A00', '-D_WIN32_WINNT=0x0A00', '-D_WIN32_IE=0x0A00',
        '-DNTDDI_VERSION=0x0A000008', '-D__USE_MINGW_ANSI_STDIO=0',
        '-target', 'x86_64-w64-mingw32', '-Wl,--export-all-symbols',
        '-include', $defines, '-include', 'windhawk_api.h',
        $lib.FullName, '-x', 'c++', $source, '-x', 'none', '-o', $OutFile,
        '-lole32', '-loleaut32', '-lruntimeobject', '-lversion', '-lgdi32', '-lshell32', '-lshcore',
        '-ladvapi32', '-ldwmapi', '-ld2d1', '-ld3d11', '-ldxgi', '-lcomctl32'
    )
    # clang écrit ses avertissements sur stderr : en PowerShell 5.1, 'Stop' les prendrait pour des erreurs.
    $ErrorActionPreference = 'Continue'
    $output = & $compiler @arguments 2>&1
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($code -ne 0 -or -not (Test-Path $OutFile)) {
        $output | ForEach-Object { Write-Host $_ }
        throw "La compilation a échoué (code $code)."
    }
}

function Install-Mod([string]$Dll) {
    $mod = "$engine\Mods\$id"

    if (Test-Path $mod) {
        $backups = Join-Path $PSScriptRoot 'sauvegardes'
        New-Item -ItemType Directory -Force $backups | Out-Null
        $backup = Join-Path $backups "$id-$(Get-Date -Format 'yyyyMMdd-HHmmss').reg"
        & reg.exe export ($mod -replace '^HKLM:', 'HKLM') $backup /y | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'La sauvegarde de la configuration existante a échoué.' }
        Write-Host "Configuration précédente sauvegardée : $backup"
    }

    # Les anti-triche n'aiment pas les injections : Windhawk reste hors de leurs dossiers.
    if (-not (Test-Path "$engine\Settings")) { New-Item "$engine\Settings" -Force | Out-Null }
    $current = (Get-ItemProperty "$engine\Settings").Exclude
    $exclude = @("$current" -split '\|' | Where-Object { $_ })
    foreach ($path in '%ProgramFiles%\Riot Vanguard\*', '%ProgramFiles(X86)%\Common Files\BattlEye\*') {
        if ($exclude -notcontains $path) { $exclude += $path }
    }
    Set-ItemProperty "$engine\Settings" -Name Exclude -Value ($exclude -join '|') -Type String

    $dllName = "${id}_${version}_$(Get-Random -Minimum 100000 -Maximum 999999).dll"
    New-Item -ItemType Directory -Force "$data\ModsSource", "$data\Engine\Mods\64" | Out-Null
    Copy-Item $Dll "$data\Engine\Mods\64\$dllName"
    Copy-Item $source "$data\ModsSource\$id.wh.cpp" -Force

    if (-not (Test-Path "$mod\Settings")) { New-Item "$mod\Settings" -Force | Out-Null }
    $settings = Get-Content $config -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($s in $settings.PSObject.Properties) {
        $type = if ($s.Value -is [string]) { 'String' } else { 'DWord' }
        # -LiteralPath et New-ItemProperty : certains noms contiennent des crochets.
        New-ItemProperty -LiteralPath "$mod\Settings" -Name $s.Name -Value $s.Value -PropertyType $type -Force | Out-Null
    }

    $now = [int]([DateTimeOffset]::UtcNow.ToUnixTimeSeconds() -band 0x7fffffff)
    Set-ItemProperty $mod -Name SettingsChangeTime -Value $now -Type DWord
    Set-ItemProperty $mod -Name Include -Value 'explorer.exe|StartMenuExperienceHost.exe|ShellExperienceHost.exe|ShellHost.exe|SearchHost.exe' -Type String
    Set-ItemProperty $mod -Name Exclude -Value '' -Type String
    Set-ItemProperty $mod -Name Architecture -Value 'x86-64' -Type String
    Set-ItemProperty $mod -Name Version -Value $version -Type String
    Set-ItemProperty $mod -Name Disabled -Value 0 -Type DWord
    # En dernier : c'est ce qui charge le mod.
    Set-ItemProperty $mod -Name LibraryFileName -Value $dllName -Type String
    return $dllName
}

# --- Vérifications ---
$build = [Environment]::OSVersion.Version.Build
if ($build -lt 22000) { throw 'Windows 11 est nécessaire.' }
if ($env:PROCESSOR_ARCHITECTURE -ne 'AMD64') { throw 'Le mod ne fonctionne que sur un Windows x64, dans un PowerShell 64 bits.' }
if ($build -lt $testedBuild) {
    Write-Warning "Version de Windows non testée (build $build). Le correctif vise la 26H2 (build $testedBuild). Avant elle, le mod officiel suffit en principe."
}

# --- Élévation ---
if (-not $DryRun -and -not (Test-Admin)) {
    Write-Host "L'installation demande les droits administrateur : accepte la demande de Windows."
    $shell = (Get-Process -Id $PID).Path
    try {
        $child = Start-Process $shell -Verb RunAs -PassThru -ArgumentList @(
            '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"",
            '-WindhawkPath', "`"$($WindhawkPath.TrimEnd('\'))`"")
    } catch {
        Write-Host 'Installation annulée : droits administrateur refusés.' -ForegroundColor Red
        exit 1
    }
    # Pas de -Wait : il attendrait aussi Windhawk, lancé par son installateur.
    $null = $child.Handle
    $child.WaitForExit()
    if ($child.ExitCode -eq 0) { Write-Host 'Installation terminée.' } else { Write-Host "L'installation a échoué." }
    exit $child.ExitCode
}

$work = Join-Path ([IO.Path]::GetTempPath()) "dock-$([Guid]::NewGuid().ToString('N'))"
$exitCode = 0
try {
    if (-not (Test-Path (Join-Path $WindhawkPath 'windhawk.exe'))) {
        if ($DryRun) { throw "Windhawk n'est pas installé dans $WindhawkPath." }
        Write-Host 'Installation de Windhawk avec winget...'
        & winget install --id RamenSoftware.Windhawk --exact --source winget
        if (-not (Test-Path (Join-Path $WindhawkPath 'windhawk.exe'))) {
            throw "Windhawk n'a pas pu être installé. Installe-le depuis https://windhawk.net puis relance ce script."
        }
    }

    New-Item -ItemType Directory $work | Out-Null
    $dll = Join-Path $work "$id.dll"
    Write-Host 'Compilation du mod (environ une minute)...'
    Build-Mod $dll
    Write-Host "Compilation réussie ($([math]::Round((Get-Item $dll).Length / 1KB)) Ko)."

    if ($DryRun) {
        Write-Host "Essai terminé : rien n'a été installé."
    } else {
        $before = Get-ShellId
        $name = Install-Mod $dll
        Write-Host "Mod installé ($name). Contrôle de la stabilité pendant 20 secondes..."
        Start-Sleep 20
        if ((Get-ShellId) -ne $before) {
            Set-ItemProperty "$engine\Mods\$id" -Name Disabled -Value 1 -Type DWord
            throw "L'Explorateur Windows a redémarré ou s'est fermé : le mod a été désactivé par précaution."
        }
        Write-Host 'Le dock est en place.'
    }
} catch {
    Write-Host "ERREUR : $($_.Exception.Message)" -ForegroundColor Red
    $exitCode = 1
} finally {
    if (Test-Path $work) { Remove-Item $work -Recurse -Force }
}
if (-not $DryRun) { Read-Host 'Appuie sur Entrée pour fermer' | Out-Null }
exit $exitCode
