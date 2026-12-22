param([ValidateSet('Maniaplanet','TrackmaniaTurbo')][string]$Name='Maniaplanet')
$ErrorActionPreference='Stop'
$op=if ($Name -eq 'Maniaplanet') {'Openplanet4'} else {'OpenplanetTurbo'}
$store="$HOME\$op\PluginStorage\PitStop"
$root=Join-Path ([Environment]::GetFolderPath('MyDocuments')) $Name
$mutex=[Threading.Mutex]::new($false,"Local\PitStop-Live-$Name")
$ownsMutex=$false
try {
    # A previous watcher can be finishing its eight-second exit grace period.
    # This hidden process may wait. The game and read-ahead launch independently.
    try { $ownsMutex=$mutex.WaitOne(11000) }
    catch [Threading.AbandonedMutexException] { $ownsMutex=$true }
    if (!$ownsMutex) {return}
    try { [Diagnostics.Process]::GetCurrentProcess().PriorityClass='BelowNormal' } catch {}
    Add-Type -Path "$PSScriptRoot\LiveIndex.cs"
    $index=[PitStopIndex]::new($root,$store)
    try { $index.Run($Name) } finally { $index.Dispose() }
    # Openplanet rotates the log at next startup. Keep only PitStop timing
    # entries after the game exits so a warm retry doesn't erase a cold run.
    $source="$HOME\$op\Openplanet.log"
    if (Test-Path -LiteralPath $source) {
        $history="$store\timings.log"
        $lines=Select-String -LiteralPath $source -Pattern '\[PitStop\]\s+(?:\[\d\d:\d\d:\d\d\.\d{3}\] )?PitStop \| (long |frames |map total=|script started|\+\d+ ms|context |local request to playground|load complete|callback gap|startup catalog|map refresh to next update|refresh to next update|watcher at boot|texture |profile to shell exit |direct map after )' |
            ForEach-Object { $_.Line } | Select-Object -First 1000
        if ($lines) {
            $previous=if (Test-Path -LiteralPath $history) { Get-Content -LiteralPath $history -Tail 4000 }
            @($previous; "Session ending $(Get-Date -Format s)"; $lines) | Set-Content -LiteralPath $history -Encoding UTF8
        }
    }
} catch {
    Add-Content -LiteralPath "$store\launch.log" -Value $_.Exception.Message
    throw
} finally {
    if ($ownsMutex) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
