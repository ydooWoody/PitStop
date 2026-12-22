# Installation selection is independent of the destination title.
function Get-PitStopInstall([string]$Folder,[string]$Game,[string]$SteamId='') {
    if (!$Folder -or ![IO.Path]::IsPathRooted($Folder)) {return}
    $exe=if ($Game -eq 'TM2') {'ManiaPlanet.exe'} else {'TrackmaniaTurbo.exe'}
    $dir=[IO.Path]::GetFullPath($Folder).TrimEnd('\','/')
    if (![IO.File]::Exists("$dir\$exe")) {return}
    $launcher="$dir\$exe"
    if ($Game -eq 'TM2' -and [IO.File]::Exists("$dir\ManiaPlanetLauncher.exe")) {
        $launcher="$dir\ManiaPlanetLauncher.exe"
    }
    if ($SteamId -match '^[1-9][0-9]{0,9}$') {$launcher="steam://rungameid/$SteamId"}
    [pscustomobject]@{Folder=$dir;Launch=$launcher;Openplanet=[IO.File]::Exists("$dir\Openplanet.dll")}
}

function Find-PitStopSteam([string[]]$Roots,[string]$Game) {
    $libraries=@($Roots)
    foreach ($steam in $Roots) {
        $vdf="$steam\steamapps\libraryfolders.vdf"
        if (![IO.File]::Exists($vdf)) {continue}
        foreach ($line in [IO.File]::ReadLines($vdf)) {
            if ($line -match '^\s*"(?:path|\d+)"\s+"([A-Za-z]:[^"]+)"') {
                $libraries+=$Matches[1].Replace('\\','\')
            }
        }
    }
    foreach ($lib in ($libraries | Sort-Object -Unique)) {
        $apps="$lib\steamapps"
        if (![IO.Directory]::Exists("$apps\common")) {continue}
        foreach ($m in Get-ChildItem -LiteralPath $apps -Filter 'appmanifest_*.acf' -File -ErrorAction SilentlyContinue) {
            if ($m.BaseName -notmatch '^appmanifest_(\d+)$') {continue}
            $id=$Matches[1]
            try {$data=[IO.File]::ReadAllText($m.FullName)} catch {continue}
            if ($data -notmatch '(?m)^\s*"appid"\s+"(\d+)"' -or $Matches[1] -ne $id) {continue}
            if ($data -match '(?m)^\s*"installdir"\s+"([^\\/:"]+)"' -and $Matches[1] -notin '.','..') {
                Get-PitStopInstall "$apps\common\$($Matches[1])" $Game $id
            }
        }
    }
}

function Find-PitStopGames([string]$Game) {
    $roots=@()
    foreach ($key in 'HKCU:\Software\Valve\Steam','HKLM:\SOFTWARE\WOW6432Node\Valve\Steam','HKLM:\SOFTWARE\Valve\Steam') {
        try {
            $s=Get-ItemProperty -LiteralPath $key -ErrorAction Stop
            $roots+=@($s.SteamPath,$s.InstallPath) | Where-Object {$_}
        } catch {}
    }
    $programs=[Environment]::GetFolderPath('ProgramFilesX86')
    $roots+="$programs\Steam"
    $byPath=@{}
    foreach ($key in 'HKLM:\SOFTWARE\Microsoft','HKLM:\SOFTWARE\WOW6432Node\Microsoft','HKCU:\Software\Microsoft') {
        foreach ($app in Get-ItemProperty "$key\Windows\CurrentVersion\Uninstall\*" -ErrorAction SilentlyContinue) {
            if ($app.DisplayName -notmatch 'ManiaPlanet|TrackMania') {continue}
            $folder=$app.InstallLocation
            if (!$folder -and $app.UninstallString -match '^"?([^"]+)\\OpenplanetUninstall\.exe"?$') {$folder=$Matches[1]}
            $id=if ($app.PSChildName -match '^Steam App (\d+)$') {$Matches[1]} else {''}
            $item=Get-PitStopInstall $folder $Game $id
            if ($item -and ($id -or !$byPath.ContainsKey($item.Folder))) {$byPath[$item.Folder]=$item}
        }
    }
    foreach ($item in Find-PitStopSteam ($roots | Sort-Object -Unique) $Game) {$byPath[$item.Folder]=$item}
    $byPath.Values | Sort-Object Folder
}

function Resolve-PitStopFolder([string]$Folder,[string]$Game) {
    if (!$Folder -or ![IO.Directory]::Exists($Folder)) {return}
    if ((Split-Path $Folder -Parent) -match '\\steamapps\\common$') {
        $lib=[IO.Directory]::GetParent($Folder).Parent.Parent.FullName
        return Find-PitStopSteam @($lib) $Game | Where-Object Folder -eq $Folder | Select-Object -First 1
    }
    Get-PitStopInstall $Folder $Game
}

function New-PitStopLaunchPlan($Installation,[string]$Game,[string]$Title) {
    $pack=if ($Game -eq 'TM2' -and $Title -ne 'Stations') {"TM$Title@nadeo"} else {''}
    [pscustomobject]@{Launch=$Installation.Launch;Folder=$Installation.Folder;Pack=$pack}
}

function Select-PitStopInstall($Choices,[string]$Game,[string]$Preference,[switch]$Choose,[switch]$Preview) {
    $all=@($Choices | Where-Object {$_})
    if (!$Choose -and [IO.File]::Exists($Preference)) {
        $saved=[IO.File]::ReadAllText($Preference).Trim()
        foreach ($item in $all) {if ($item.Folder -eq $saved) {return $item}}
        $custom=Resolve-PitStopFolder $saved $Game
        if ($custom) {return $custom}
    }
    $preferred=@($all | Where-Object Openplanet)
    if (!$Choose -and $preferred.Count -eq 1) {return $preferred[0]}
    if (!$Choose -and $all.Count -eq 1) {return $all[0]}
    if ($Preview) {throw "Run Choose $Game.cmd to select an installation."}
    Write-Host "Choose the $Game installation you normally use. PitStop will remember it."
    for ($i=0;$i -lt $all.Count;$i++) {
        $tag=if ($all[$i].Openplanet) {'Openplanet'} else {'Openplanet not detected'}
        Write-Host ("{0}. {1} [{2}]" -f ($i+1),$all[$i].Folder,$tag)
    }
    Write-Host '0. Browse for the game executable'
    $answer=Read-Host 'Number (Enter cancels)'
    if ($answer -notmatch '^\d+$' -or [int]$answer -gt $all.Count) {throw 'Selection cancelled.'}
    if ([int]$answer -eq 0) {
        Add-Type -AssemblyName System.Windows.Forms
        $dialog=New-Object System.Windows.Forms.OpenFileDialog
        $exe=if ($Game -eq 'TM2') {'ManiaPlanet.exe'} else {'TrackmaniaTurbo.exe'}
        $dialog.Filter="$exe|$exe"
        try {
            if ($dialog.ShowDialog() -ne 'OK') {throw 'Selection cancelled.'}
            $dir=[IO.Path]::GetDirectoryName($dialog.FileName)
        } finally {$dialog.Dispose()}
        $pick=$all | Where-Object Folder -eq $dir | Select-Object -First 1
        if (!$pick) {$pick=Resolve-PitStopFolder $dir $Game}
        if (!$pick) {throw "Could not resolve $exe. For Steam, check that the installation has a game manifest."}
    } else {$pick=$all[[int]$answer-1]}
    [IO.File]::WriteAllText($Preference,$pick.Folder,[Text.UTF8Encoding]::new($false))
    return $pick
}
