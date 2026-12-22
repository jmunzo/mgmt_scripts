# Installs CJK Language Packs for all existing users on the workstation, including Default User for new accounts
#
# Requires a network path containing the extracted contents of the Languages and Optional Features ISO from Microsoft -
# https://learn.microsoft.com/en-us/azure/virtual-desktop/windows-11-language-packs#prerequisites
#
# Also requires a GPO login script to populate the language bar for users

function Set-CJKAllUsers {

    param (
        [Parameter(Mandatory=$true, Position=0)]
        [string]
        $NetworkPath
    )

    # Check path...
    if (Test-Path $NetworkPath) {

        # Define Languages
        $Languages = @( 
        "zh-CN",
        "zh-TW",
        "ja-JP",
        "ko-KR"
        )
        
        # Make a folder
        New-Item -ItemType Directory -Path "C:\Windows\Temp\Lang" -Force
        
        # Let's go!
        foreach ($LanguageToAdd in $Languages) {
            # Copy Bulk Items
            Copy-Item "$NetworkPath\*Basic-$LanguageToAdd*.cab" -Destination "C:\Windows\Temp\Lang\"
            
            # Copy and Run Dependencies First
            if ($LanguageToAdd -eq "zh-TW") {
                Copy-Item "$NetworkPath\*Hant*.cab" -Destination "C:\Windows\Temp\Lang\"
                Get-ChildItem "$NetworkPath\*Hant*.cab" | ForEach-Object { Add-WindowsPackage -Online -PackagePath $_.FullName }
            }
            if ($LanguageToAdd -eq "ja-JP") {
                Copy-Item "$NetworkPath\*Jpan*.cab" -Destination "C:\Windows\Temp\Lang\"
                Get-ChildItem "$NetworkPath\*Jpan*.cab" | ForEach-Object { Add-WindowsPackage -Online -PackagePath $_.FullName }
            }
            if ($LanguageToAdd -eq "ko-KR") {
                Copy-Item "$NetworkPath\*Kore*.cab" -Destination "C:\Windows\Temp\Lang\"
                Get-ChildItem "C:\Windows\Temp\Lang\*Kore*.cab" | ForEach-Object { Add-WindowsPackage -Online -PackagePath $_.FullName }
            }
            
            # Install    
            Get-ChildItem "C:\Windows\Temp\Lang\*Basic-$LanguageToAdd*.cab" | ForEach-Object { Add-WindowsPackage -Online -PackagePath $_.FullName }
            Add-WindowsCapability -Online -Name "Language.Basic~~~$LanguageToAdd~0.0.1.0" -Source "C:\Windows\Temp\Lang" -LimitAccess
            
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
                
                # Add Language Pack
                if (Test-Path $RegPath) {
                    $CurrentLangs = (Get-ItemProperty -Path $RegPath -Name "Languages" -ErrorAction SilentlyContinue).Languages
                    if ($CurrentLangs -notcontains $LanguageToAdd) {
                        $UpdatedLangs = @($CurrentLangs) + $LanguageToAdd
                        Set-ItemProperty -Path $RegPath -Name "Languages" -Value $UpdatedLangs
                    }
                }
                
                # Add Language Bar
                if (-not (Test-Path $RegPathLB)) {
                    New-Item -Path $RegPathLB -Force | Out-Null
                }
                Set-ItemProperty -Path $RegPathLB -Name "ShowStatus" -Value 2 -Type DWord -Force
                
                # Add Keyboard Layout
                if (-not (Test-Path $RegPathKL)) {
                    New-Item -Path $RegPathKL -Force | Out-Null
                }
                
                # Check Existing KLs first
                $KeyLayouts = (Get-Item -Path $RegPathKL).GetValueNames() -match '^\d+$' # We only want names that are numbers
                $KeyLayouts = $KeyLayouts | Sort-Object # Sort values just in case
                $LayoutCount = 1
                $addKL = $true
                if ($KeyLayouts) {
                    foreach ($KeyLayout in $KeyLayouts) {
                        $LayoutCount = [int]$KeyLayout
                        # If the KeyLayout exists already, there's nothing to add
                        if ($(Get-ItemPropertyValue -Path $RegPathKL -Name $KeyLayout) -eq "$KBLayout") {
                            $addKL = $false
                        }
                    }
                }
                # Add KL if needed
                if ($addKL -eq $true) {
                    $LayoutCount = $LayoutCount + 1
                    Set-ItemProperty -Path $RegPathKL -Name "$LayoutCount" -Value $KBLayout -Type String -Force
                }
                
                # Unload hive if we manually loaded it
                if ($HiveLoaded) {
                    [gc]::Collect()
                    reg unload "HKU\$SID" | Out-Null
                }
            }
        }
    } else {
        Write-Error "Invalid network path."
        exit 1
    }
}
