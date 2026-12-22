param([string]$Documents = [Environment]::GetFolderPath('MyDocuments'), [string]$ProfileRoot = $HOME,
      [ValidateSet('Both','Maniaplanet','TrackmaniaTurbo')][string]$Only='Both')
$ErrorActionPreference = 'Stop'
foreach ($pair in @(@('Maniaplanet','Openplanet4'),@('TrackmaniaTurbo','OpenplanetTurbo'))) {
    if ($Only -ne 'Both' -and $pair[0] -ne $Only) { continue }
    $root = Join-Path $Documents $pair[0]
    $op = Join-Path $ProfileRoot $pair[1]
    if (!(Test-Path -LiteralPath $root) -or !(Test-Path -LiteralPath $op)) { continue }
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $dest = "$op\PluginStorage\PitStop"
    [IO.Directory]::CreateDirectory($dest) | Out-Null
    $files = foreach ($folder in 'Replays','Maps') {
        $dir = Join-Path $root $folder
        if (!(Test-Path -LiteralPath $dir)) { continue }
        $pattern = if ($folder -eq 'Maps') { '\.(Map|Challenge)\.Gbx$' } else { '\.Replay\.Gbx$' }
        Get-ChildItem -LiteralPath $dir -Filter '*.gbx' -File -Recurse | Where-Object Name -Match $pattern
    }
    [string[]]$lines = @(foreach ($file in ($files | Sort-Object LastWriteTimeUtc -Descending)) {
        $file.FullName.Substring($root.Length+1).Replace('\','/')
    })
    $tmp = "$dest\$([guid]::NewGuid()).tmp"
    [IO.File]::WriteAllLines($tmp,$lines,[Text.UTF8Encoding]::new($false))
    $out = "$dest\library.txt"
    if ([IO.File]::Exists($out)) { [IO.File]::Replace($tmp,$out,"$dest\previous.txt") }
    else { [IO.File]::Move($tmp,$out) }
    Write-Host "$($pair[0]) - $($lines.Count) paths in $($watch.ElapsedMilliseconds) ms"
}
