# Removes CJK Language Features from all accounts.
# Basically an 'undo' script for set-cjkallusers.ps1

function Clear-CJKAllUsers {
    
    # Define Languages
    $Languages = @( 
    "zh-CN",
    "zh-TW",
    "ja-JP",
    "ko-KR"
    )
    
    # Let's go!
    foreach ($LanguageToRemove in $Languages) {
    
        # Uninstall Language
        Uninstall-Language -Language $LanguageToRemove
    
        # Get Keyboard Layout Code
        $KBLayout = switch ($LanguageToAdd) {
            "zh-CN" { "00000804" }
            "zh-TW" { "00000404" }
            "ja-JP" { "00000411" }
            "ko-KR" { "00000412" }
        }
    
        # Get all existing local user profiles (excluding system accounts)
        $UserProfiles = Get-CimInstance Win32_UserProfile | Where-Object { $_.Special -eq $false }
        
        # Stuff the Default User in there too
        $DefUser = [PSCustomObject]@{
            SID = "Test"
            LocalPath = "C:\Users\Default"
        }
        $UserProfiles += $DefUser # Combine...
        
        # Make the Reg Changes
        foreach ($Profile in $UserProfiles) {
            $SID = $Profile.SID
        
            # RegPath for Language Pack
            $RegPath = "Registry::HKEY_USERS\$SID\Control Panel\International\User Profile"
    
            # RegPath for Language Bar
            $RegPathLB = "Registry::HKEY_USERS\$SID\Software\Microsoft\CTF\LangBar"
    
            # RegPath for Keyboard Layout
            $RegPathKL = "Registry::HKEY_USERS\$SID\Keyboard Layout\Preload"
            
            # Load NTUSER.DAT if the user is currently logged off
            $HiveLoaded = $false
            if (-not (Test-Path "Registry::HKEY_USERS\$SID")) {
                reg load "HKU\$SID" "$($Profile.LocalPath)\NTUSER.DAT" | Out-Null
                $HiveLoaded = $true
            }
        
            # Remove Language Pack
            if (Test-Path $RegPath) {
                $CurrentLangs = (Get-ItemProperty -Path $RegPath -Name "Languages" -ErrorAction SilentlyContinue).Languages
                $UpdatedLangs = @($CurrentLangs[0])
                Set-ItemProperty -Path $RegPath -Name "Languages" -Value $UpdatedLangs
            }
    
            # Remove Language Bar
            if (Test-Path $RegPathLB) {
                Remove-ItemProperty -Path $RegPathLB -Name "ShowStatus" -Force
            }
    
            # Remove Key Layouts
            $KeyLayouts = (Get-Item -Path $RegPathKL).GetValueNames() -match '^\d+$'
    
            if ($KeyLayouts) {
                foreach ($KeyLayout in $KeyLayouts) {
                    if ($(Get-ItemPropertyValue -Path $RegPathKL -Name $KeyLayout) -eq "$KBLayout") {
                        Remove-ItemProperty -Path $RegPathKL -Name $KeyLayout
                    }
                }
            }
    
            # Unload hive if we manually loaded it
            if ($HiveLoaded) {
                [gc]::Collect()
                reg unload "HKU\$SID" | Out-Null
            }
        }
    }
}
