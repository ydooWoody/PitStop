param([switch]$Install)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$package = Join-Path $PSScriptRoot 'PitStop.op'
$tmp = "$package.$([guid]::NewGuid()).tmp"
[IO.Compression.ZipFile]::CreateFromDirectory("$PSScriptRoot\plugin",$tmp)
Copy-Item -LiteralPath $tmp -Destination $package -Force
Remove-Item -LiteralPath $tmp
if ($Install) {
    foreach ($op in 'Openplanet4','OpenplanetTurbo') {
        $dir = "$HOME\$op\Plugins"
        if (!(Test-Path -LiteralPath $dir)) { continue }
        $dest = "$dir\PitStop.op"
        if (Test-Path -LiteralPath $dest) {
            Copy-Item -LiteralPath $dest -Destination "$PSScriptRoot\$op-previous.op" -Force
        }
        Copy-Item -LiteralPath $package -Destination $dest -Force
        Write-Host "Installed $dest"
    }
}
