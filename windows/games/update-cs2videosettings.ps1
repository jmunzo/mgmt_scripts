# FIXES CS2 MINIMIZING WHEN IN BACKGROUND / SECOND MONITOR

function Update-CS2VideoSettings {
    # Check for Steam
    $STEAM = Resolve-Path $(Get-ItemProperty -Path "HKCU:\SOFTWARE\Valve\Steam" -ErrorAction SilentlyContinue).SteamPath
    if (-not (Test-Path "$STEAM\steam.exe")) {
        Write-Host "Steam not found!  Exiting..."
        exit 1
    }

    # Get path(s) of cs2_video.txt
    $vidPath = @()
    (Get-ChildItem "$STEAM\userdata\").Name | ForEach-Object {
        if (Test-Path "$STEAM\userdata\$_\730\local\cfg\cs2_video.txt") {
            $vidPath += "$STEAM\userdata\$_\730\local\cfg\cs2_video.txt"
        }
    }
    
    # Go through each cs2_video.txt config, and update...
    foreach ($vid in $vidPath) {    
        # Parse TXT content into kvpairs
        $ht = [ordered]@{}
        Get-Content "$vid" | ForEach-Object {
            $kvp = $_.Split("`t")
            $k = $kvp[1]
            $v = $kvp[3]
        
            if ($k -ne $null){
                $ht.Add("$k", "$v")
            }
        }
    
        # Check values
        Write-Host "Checking $vid"
    
        if ($ht.'"setting.fullscreen_min_on_focus_loss"' -cnotmatch '"0"') {
            Write-Host -NoNewLine "Value is incorrect - "
    
            # Modify the values
            $ht.'"setting.fullscreen_min_on_focus_loss"' = '"0"'
            
            # Reform the TXT file
            $o = '"video.cfg"' + "`n" + '{' + $($ht.GetEnumerator() | ForEach-Object {"`n`t$($_.Name)`t`t$($_.Value)"}) + "`n" + '}'
            $o | Out-File "$vid"
    
            Write-Host "Updated file!"
        } else {
            Write-Host "Value was correct - Skipping file!"
        }
    }
}

Export-ModuleMember -function Update-CS2VideoSettings
