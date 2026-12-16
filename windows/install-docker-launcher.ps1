# Run from Windows PowerShell or via "just docker-launcher" inside NixOS.
[CmdletBinding()]
param([switch]$ReplaceExisting)

$ErrorActionPreference = 'Stop'
$compiler = "$env:SystemRoot\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
$bin = "$env:USERPROFILE\.local\bin"
$target = "$bin\docker.exe"
if (![IO.File]::Exists($compiler)) {
    throw "Missing the x64 .NET Framework C# compiler at $compiler"
}
if ([IO.File]::Exists($target) -and !$ReplaceExisting) {
    $product = [Diagnostics.FileVersionInfo]::GetVersionInfo($target).ProductName
    if ($product -ne 'NixOS WSL Docker launcher') {
        throw "Another executable exists at $target. Review it before using -ReplaceExisting."
    }
}

# Build separately so a compiler error leaves a working launcher in place.
[void][IO.Directory]::CreateDirectory($bin)
$build = "$bin\docker-$([guid]::NewGuid()).exe"
try {
    & $compiler /nologo /optimize+ /platform:x64 "/out:$build" "$PSScriptRoot\docker-wsl.cs"
    if ($LASTEXITCODE -ne 0) { throw "C# compiler exited with $LASTEXITCODE" }
    if ([IO.File]::Exists($target)) {
        [IO.File]::Replace($build, $target, [System.Management.Automation.Language.NullString]::Value)
    } else {
        [IO.File]::Move($build, $target)
    }
} finally {
    [IO.File]::Delete($build)
}

# Keep literal environment references and the registry type of the existing PATH.
$key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
try {
    $raw = $key.GetValue('Path', $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
    $entries = foreach ($entry in ([string]$raw -split ';')) {
        [Environment]::ExpandEnvironmentVariables($entry.Trim().Trim('"').TrimEnd('\'))
    }
    if ($entries -notcontains $bin) {
        $kind = if ($null -eq $raw) { [Microsoft.Win32.RegistryValueKind]::ExpandString } else { $key.GetValueKind('Path') }
        $path = if ($raw) { "$bin;$raw" } else { $bin }
        $key.SetValue('Path', $path, $kind)
        Write-Host 'Updated user PATH. Sign out of Windows and back in to refresh existing sessions.'
    }
} finally {
    $key.Close()
}
if (($env:Path -split ';') -notcontains $bin) { $env:Path = "$bin;$env:Path" }
Write-Host "Installed $target"
if ((Get-Command docker).Source -ne $target) {
    Write-Warning 'A different docker command takes precedence. Check Get-Command docker -All in PowerShell.'
}
