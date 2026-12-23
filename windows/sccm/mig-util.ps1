###########################################
# DEVICE MIGRATION UTILITY
#
# GUI tool that facilitates device
# upgrades / replacements using SCCM,
# USMT, and AD.
#
# Transfers AD groups, creates a USMT
# association in SCCM, and generates 
# network registration requests.
###########################################

function Start-DeviceMigrationUtility {
    [CmdletBinding()]
    Param (
        [Parameter(Mandatory=$true, Position=0)]
        [string]
        $SiteCode,
        [Parameter(Mandatory=$true, Position=1)]
        [string]
        $SiteServer
    )

    Process {
        Add-Type -AssemblyName System.Windows.Forms
        Add-Type -AssemblyName System.Drawing
        
        ###########################################
        #region INFORMATION
        ###########################################
        
        $scriptName = "DEVICE MIGRATION UTILITY"
        $verNumber = "1.2.0"
        $devName = "J. Munzo"
        
        #endregion
        
        ###########################################
        #region RENDER CONSOLE
        ###########################################
        
        # RENDER CONSOLE
        Write-Host "###########################################`r`n#`r`n# $scriptName`r`n# Version $verNumber`r`n#`r`n# $devName`r`n#`r`n###########################################`r`n"
        
        #endregion
        
        
        ###########################################
        #region IMPORT MODULES
        ###########################################
        
        Import-Module "$env:SMS_ADMIN_UI_PATH\..\ConfigurationManager.psd1"
        if (-not (Get-PSDrive -Name $SiteCode -PSProvider CMSite -ErrorAction SilentlyContinue)) {
            New-PSDrive -Name $SiteCode -PSProvider CMSite -Root $SiteServer
        }
        Set-Location "${SiteCode}:\"
        
        Write-Host "`r`n"

        #endregion
        
        
        ###########################################
        #region SOURCE CLIENT
        ###########################################
        
        # SOURCE MACHINE LOOKUP
        $sourceLookup = {
        
            if ($sourceText.Text -ne "") {
                # Deactivate Button and Field
                $sourceText.ReadOnly = $true
                $sourceSubmit.Enabled = $false

                Write-Host "Looking up source device..."
        
                # Set the variables and look up the machine
                $sourceLookupName = $sourceText.Text
                $sourceLookupSerial = ((Get-CimInstance Win32_BIOS -ComputerName $sourceLookupName -ErrorAction SilentlyContinue).SerialNumber | Out-String)
                $sourceIPs = (Get-CMResource -ResourceId (Get-CMDevice -Name $sourceLookupName).ResourceID -Fast).IPAddresses
                $sourceLookupIP = $sourceIPs[0]
                $sourceMACs = (Get-CMResource -ResourceId (Get-CMDevice -Name $sourceLookupName).ResourceID -Fast).MacAddresses
                $sourceLookupMAC = $sourceMACs.Replace(":", "")
                $sourceLookupADGroupMembers = (Get-ADComputer $sourceLookupName -Properties MemberOf).MemberOf
                $sourceLookupADGroups = foreach ($group in $sourceLookupADGroupMembers) { "$((Get-ADGroup $group).SAMAccountName)" + "`r`n" }
                
                # Update the text fields
                $sourceSerial.Text = $sourceLookupSerial
                $sourceIP.Text = $sourceLookupIP
                $sourceMAC.Text = $sourceLookupMAC
                $sourceADGroups.Text = $sourceLookupADGroups
                
                # Refresh the fields
                $sourceSerial.Refresh()
                $sourceIP.Refresh()
                $sourceMAC.Refresh()
                $sourceADGroups.Refresh()
        
                # Check if Source and Destination have been provided...
                if (($sourceIP.Text -ne "") -and ($destIP.Text -ne ""))
                {
                    # Enable Utilities
                    $profileMigrationButton.Enabled = $true
                    $migrateADGroupsButton.Enabled = $true
                    $hostmasterButton1.Enabled = $true
                    $hostmasterButton2.Enabled = $true
                    $hostmasterButton3.Enabled = $true
                }

                Write-Host "Done."
            }
        }
        
        #endregion
        
        
        ###########################################
        #region DESTINATION CLIENT
        ###########################################
        
        # DESTINATION MACHINE LOOKUP
        $destLookup = {
            
            if ($destText.Text -ne "") {
                # Deactivate Button and Field
                $destText.ReadOnly = $true
                $destSubmit.Enabled = $false

                Write-Host "Looking up destination device..."
        
                # Set the variables and look up the machine
                $destLookupName = $destText.Text
                $destLookupSerial = ((Get-CimInstance Win32_BIOS -computername $destLookupName -ErrorAction SilentlyContinue).SerialNumber | Out-String)
                $destIPs = (Get-CMResource -ResourceId (Get-CMDevice -Name $destLookupName).ResourceId -Fast).IPAddresses
                $destLookupIP = $destIPs[0]
                $destMACs = (Get-CMResource -ResourceId (Get-CMDevice -Name $destLookupName).ResourceID -Fast).MacAddresses
                $destLookupMAC = $destMACs.Replace(":", "")
                $destLookupADGroupMembers = (Get-ADComputer $destLookupName -Properties MemberOf).MemberOf
                $destLookupADGroups = foreach ($group in $destLookupADGroupMembers) { "$((Get-ADGroup $group).SAMAccountName)" + "`r`n" }
                
                # Update the text fields
                $destSerial.Text = $destLookupSerial
                $destIP.Text = $destLookupIP
                $destMAC.Text = $destLookupMAC
                $destADGroups.Text = $destLookupADGroups
                
                # Refresh the fields
                $destSerial.Refresh()
                $destIP.Refresh()
                $destMAC.Refresh()
                $destADGroups.Refresh()
        
                # Check if Source and Destination have been provided...
                if (($sourceIP.Text -ne "") -and ($destIP.Text -ne ""))
                {
                    # Enable Utilities
                    $profileMigrationButton.Enabled = $true
                    $migrateADGroupsButton.Enabled = $true
                    $hostmasterButton1.Enabled = $true
                    $hostmasterButton2.Enabled = $true
                    $hostmasterButton3.Enabled = $true
                }

                Write-Host "Done."
            }
        }
        
        #endregion
        
        
        ###########################################
        #region AD MIGRATION
        ###########################################
        
        # AD MIGRATION
        $migrateADGroups = {
        
            # Set variables
            $sourceLookupName = $sourceText.Text
            $destLookupName = $destText.Text
            $destLookupNameAD = $destText.Text + "$"
            $proceedMigrateAD = $true
        
            # Get the Users directory of the destination machine, to determine if it's live in the field
            Set-Location "$env:SystemDrive\"
            $adminSIDs = (Get-LocalGroupMember -Group "Administrators").SID.Value

            Write-Host "Checking if destination device is in use..."

            $userFolders = (Get-CimInstance -ComputerName $destLookupName -ClassName Win32_UserProfile | Where-Object { -not $_.Special -and $_.SID -notin $adminSIDs }).LocalPath
            if ($userFolders) {
                $proceedMigrateAD = $false
                foreach ($user in $userFolders) {
                    Write-Host "User account detected: " $user.Split('\')[-1] -ForegroundColor Red
                }
            } else {
                Write-Host "Done."
            }

            Set-Location "${SiteCode}:\"
        
            # If the machine is not in use (no extraneous user dirs) continue...
            if ($proceedMigrateAD -eq $true) {
        
                # Grab the AD Groups of the Source Machine
                $sourceLookupADGroupMembers = (Get-ADComputer $sourceLookupName -Properties MemberOf).MemberOf
                
                # Add the Destination Machine to the AD Groups
                foreach ($group in $sourceLookupADGroupMembers) {
                    $sourceLookupADGroups = $(Get-ADGroup $group).SAMAccountName
        
                    if (($sourceLookupADGroups -ne "USMT Restore") -and ($sourceLookupADGroups -ne "USMT Capture")) {
                        Add-ADGroupMember -Identity $sourceLookupADGroups -Members $destLookupNameAD
                    }
                }
        
                # Refresh the Destination Machine information
                $destLookupADGroupMembers = (Get-ADComputer $destLookupName -Properties MemberOf).MemberOf
                $destLookupADGroups = foreach ($group in $destLookupADGroupMembers) { "$((Get-ADGroup $group).SAMAccountName)" + "`r`n" }
        
                # Refresh the fields
                $destADGroups.Text = $destLookupADGroups
                $destADGroups.Refresh()
            } else {
                Write-Host "THE DESTINATION WORKSTATION MAY BE IN USE!`r`nTRANSFER ABORTED!" -ForegroundColor Red
            
                # Set notification
                $processNotification.Text = "Warning"
                $processNotificationLabel.Text = "User profiles have been detected on the Destination workstation.`n`r`n`rActive Directory Group transfer and profile migration features have been disabled for security purposes.`n`r`n`rClick OK to return to the previous screen."
                $processNotification.ShowDialog()
            }
        }
        
        #endregion
        
        
        ###########################################
        #region PROFILE MIGRATION
        ###########################################
        
        # LAUNCH PROFILE MIGRATION
        $launchProfileMigration = {
            
            # Set vars
            $destLookupName = $destText.Text
            $proceedLaunchProfileMigration = $true
        
            # Get the Users directory of the destination machine, to determine if it's live in the field
            Set-Location "$env:SystemDrive\"
            $adminSIDs = (Get-LocalGroupMember -Group "Administrators").SID.Value
            Write-Host "Checking if destination device is in use..."
            $userFolders = (Get-CimInstance -ComputerName $destLookupName -ClassName Win32_UserProfile | Where-Object { -not $_.Special -and $_.SID -notin $adminSIDs }).LocalPath
            if ($userFolders) {
                $proceedLaunchProfileMigration = $false
                foreach ($user in $userFolders) {
                    Write-Host "User account detected: " $user.Split('\')[-1] -ForegroundColor Red
                }
            } else {
                Write-Host "Done."
            }
            Set-Location "${SiteCode}:\"

            # If the machine is in use, show a warning...
            if ($proceedLaunchProfileMigration -eq $false) {
                Write-Host "WARNING: THE DESTINATION WORKSTATION MAY BE IN USE!" -ForegroundColor Red
                
                # Set notification
                $processNotification.Text = "Warning"
                $processNotificationLabel.Text = "User profiles have been detected on the Destination workstation.`n`r`n`rPlease proceed with caution, and make absolutely sure that you want to migrate this workstation."
                $processNotification.TopMost = $true
                $processNotification.ShowDialog()

                # OK to proceed...
                $proceedLaunchProfileMigration = $true
            }
        
            # Proceed...
            if ($proceedLaunchProfileMigration -eq $true) {
        
                # Set vars
                $sourceMachineText.Text = $sourceText.Text
                $destMachineText.Text = $destText.Text
                $accountText.Text = ((Get-CMUserDeviceAffinity -DeviceName $sourceText.Text).UniqueUsername | Select-Object -First 1) -creplace '^[^\\]*\\', ''
        
                # Enable the Button and Fields
                $profileMigrationSubmit.Enabled = $true
                $sourceMachineText.ReadOnly = $true
                $destMachineText.ReadOnly = $true
                $accountText.ReadOnly = $false
        
                # Hide the Success Label
                $successLabel.Visible = $false
        
                # Refresh labels
                $sourceMachineText.Refresh()
                $destMachineText.Refresh()
                $accountText.Refresh()
        
                # Render the window
                $form2.Topmost = $true
                $form2.ShowDialog()
            }
        }

        # CONFIGURE USMT
        $configureUSMT = {
            # Disable the Button and Fields
            $profileMigrationSubmit.Enabled = $false
            $sourceMachineText.ReadOnly = $true
            $destMachineText.ReadOnly = $true
            $accountText.ReadOnly = $true
            
            if ($accountText.Text -eq "")
            {
                New-USMTAssociation -CaptureComputer $sourceMachineText.Text -RestoreComputer $destMachineText.Text -MigrationBehavior CaptureAndRestoreAllUserAccounts
                $successLabel.Visible = $true
            }
            elseif ($accountText.Text -ne "")
            {
                New-USMTAssociation -CaptureComputer $sourceMachineText.Text -RestoreComputer $destMachineText.Text -MigrationBehavior CaptureAndRestoreSpecifiedUserAccounts -User $accountText.Text
                $successLabel.Visible = $true
            }
        }
        
        #endregion
        
        
        ###########################################
        #region HOSTMASTER FUNCTIONS
        ###########################################
        
        # GENERATE HOSTMASTER TEXT - USE OLD DNS
        $hostmasterGenerateOldDNS = {
            $hostmasterText.Text = "change " + $sourceText.Text + "." + (Get-ADDomain).Forest + " pc windows $($sourceIP.Text) $($destMAC.Text)"
            $hostmasterText.Refresh()
        }

        # GENERATE HOSTMASTER TEXT - USE NEW DNS
        $hostmasterGenerateNewDNS = {
            $hostmasterText.Text = "delete " + $sourceText.Text + "." + (Get-ADDomain).Forest + "`r`nadd " + $destText.Text + "." + (Get-ADDomain).Forest + " pc windows $($sourceIP.Text) $($destMAC.Text)"
            $hostmasterText.Refresh()
        
        }

        # COPY HOSTMASTER TEXT TO CLIPBOARD
        $hostmasterCopyToClip = {
            Set-Clipboard -Value $hostmasterText.Text
        }
        
        #endregion
        
        
        ###########################################
        #region PROCESS NOTIFICATION FUNCTIONS
        ###########################################
        
        # ABOUT FUNCTIONS
        $showAbout = {
        
            $processNotification.Text = "About"
            $processNotificationLabel.Text = $scriptName + " - v" + $verNumber + "`n`r`n`r$devName"
            $processNotification.ShowDialog()
        
        }

        # PROCESS NOTIFICATION FUNCTIONS
        $processNotificationAcknowledge = {
        
            $processNotification.Close()
            $processNotificationLabel.Text = ""
            $processNotification.Text = ""
        
        }
        
        #endregion
        
        
        ###########################################
        #region FORM INITIALIZATION
        ###########################################
        
        # FORM VARIABLES (CLEAR FUNCTION)
        $clearForm = {
        
          # Source Text
          $sourceText.Text = ""; $sourceText.Refresh()
          $sourceSerial.Text = ""; $sourceSerial.Refresh()
          $sourceIP.Text = ""; $sourceIP.Refresh()
          $sourceMAC.Text = ""; $sourceMAC.Refresh()
          $sourceADGroups.Text = ""; $sourceADGroups.Refresh()
        
          # Dest Text
          $destText.Text = ""; $destText.Refresh()
          $destSerial.Text = ""; $destSerial.Refresh()
          $destIP.Text = ""; $destIP.Refresh()
          $destMAC.Text = ""; $destMAC.Refresh()
          $destADGroups.Text = ""; $destADGroups.Refresh()
        
          # Hostmaster Text
          $hostmasterText.Text = ""; $hostmasterText.Refresh()
        
          # Enable Fields
          $sourceText.ReadOnly = $false
          $destText.ReadOnly = $false
        
          # Enable Buttons
          $sourceSubmit.Enabled = $true
          $destSubmit.Enabled = $true
        
          # Disable Buttons
          $migrateADGroupsButton.Enabled = $false
          $profileMigrationButton.Enabled = $false
          $hostmasterButton1.Enabled = $false
          $hostmasterButton2.Enabled = $false
          $hostmasterButton3.Enabled = $false
        
          # Set Location
          Set-Location "${SiteCode}:\"
        
        }
        
        #endregion
        
        
        ###########################################
        #region FORM CONFIGURATION
        ###########################################
        
        # FORM PARAMETERS
        $form = New-Object System.Windows.Forms.Form
            $form.Text = $scriptName + " - v" + $verNumber
            $form.Size = New-Object System.Drawing.Size(500,700)
            $form.StartPosition = "CenterScreen"
            $form.FormBorderStyle = "Fixed3D"
            $form.MaximizeBox = $false
            $form.TopMost = $true
        
        # MENU STRIP
        # Menu Items  
        $helpToolStripMenuItem = new-object System.Windows.Forms.ToolStripMenuItem
            $aboutToolStripMenuItem = new-object System.Windows.Forms.ToolStripMenuItem
        
        # Menu Strip
        $menuStrip = new-object System.Windows.Forms.MenuStrip
            $menuStrip.Items.AddRange(@($helpToolStripMenuItem))
            $menuStrip.Location = new-object System.Drawing.Point(0,0)
            $menuStrip.Name = "MS_Main"
            $menuStrip.Size = new-object System.Drawing.Size(354,24)
            $menuStrip.TabIndex = 0
            $menuStrip.Text = "menuStrip1"
        
        # Help Toolstrip
        $helpToolStripMenuItem.DropDownItems.AddRange(@($aboutToolStripMenuItem))
            $helpToolStripMenuItem.Name = "helpToolStripMenuItem"
            $helpToolStripMenuItem.Size = new-object System.Drawing.Size(35,20)
            $helpToolStripMenuItem.Text = "&Help"
        
            # About Toolstrip
            $aboutToolStripMenuItem.Name = "aboutToolStripMenuItem"
                $aboutToolStripMenuItem.Size = new-object System.Drawing.Size(152,22)
                $aboutToolStripMenuItem.Text = "&About"
                $aboutToolStripMenuItem.Add_Click($showAbout)
        
        # Add Menu Strip
        $form.Controls.Add($menuStrip)
        $form.MainMenuStrip = $menuStrip

        # SIDEBARLABELS
        $nameLabel = New-Object System.Windows.Forms.Label
            $nameLabel.Location = New-Object System.Drawing.Point(20,53)
            $nameLabel.Size = New-Object System.Drawing.Size(50,20)
            $nameLabel.Text = "Name:"
            $form.Controls.Add($nameLabel)
        
        $serialLabel = New-Object System.Windows.Forms.Label
            $serialLabel.Location = New-Object System.Drawing.Point(20,113)
            $serialLabel.Size = New-Object System.Drawing.Size(50,20)
            $serialLabel.Text = "Serial:"
            $form.Controls.Add($serialLabel)
        
        $ipLabel = New-Object System.Windows.Forms.Label
            $ipLabel.Location = New-Object System.Drawing.Point(20,143)
            $ipLabel.Size = New-Object System.Drawing.Size(50,20)
            $ipLabel.Text = "IP:"
            $form.Controls.Add($ipLabel)
        
        $macLabel = New-Object System.Windows.Forms.Label
            $macLabel.Location = New-Object System.Drawing.Point(20,173)
            $macLabel.Size = New-Object System.Drawing.Size(50,20)
            $macLabel.Text = "MAC:"
            $form.Controls.Add($macLabel)
        
        $adLabel = New-Object System.Windows.Forms.Label
            $adLabel.Location = New-Object System.Drawing.Point(20,203)
            $adLabel.Size = New-Object System.Drawing.Size(50,60)
            $adLabel.Text = "Groups:"
            $form.Controls.Add($adLabel)

        # SOURCE MACHINE INFORMATION
        $sourceText = New-Object System.Windows.Forms.TextBox
            $sourceText.Location = New-Object System.Drawing.Point(90,50)
            $sourceText.Size = New-Object System.Drawing.Size(150,20)
            $form.Controls.Add($sourceText)
        
        $sourceSubmit = New-Object System.Windows.Forms.Button
            $sourceSubmit.Location = New-Object System.Drawing.Point(130,75)
            $sourceSubmit.Size = New-Object System.Drawing.Size(75,23)
            $sourceSubmit.Text = 'Submit'
            $form.Controls.AddRange(@($sourceSubmit))
            $sourceSubmit.Add_Click($sourceLookup)
        
        $sourceSerial = New-Object System.Windows.Forms.TextBox
            $sourceSerial.Location = New-Object System.Drawing.Point(90,110)
            $sourceSerial.Size = New-Object System.Drawing.Size(150,20)
            $sourceSerial.ReadOnly = $true
            $form.Controls.Add($sourceSerial)
        
        $sourceIP = New-Object System.Windows.Forms.TextBox
            $sourceIP.Location = New-Object System.Drawing.Point(90,140)
            $sourceIP.Size = New-Object System.Drawing.Size(150,20)
            $sourceIP.ReadOnly = $true
            $form.Controls.Add($sourceIP)
        
        $sourceMAC = New-Object System.Windows.Forms.TextBox
            $sourceMAC.Location = New-Object System.Drawing.Point(90,170)
            $sourceMAC.Size = New-Object System.Drawing.Size(150,20)
            $sourceMAC.ReadOnly = $true
            $form.Controls.Add($sourceMAC)
        
        $sourceADGroups = New-Object System.Windows.Forms.TextBox
            $sourceADGroups.Multiline = $true
            $sourceADGroups.Scrollbars = "Vertical"
            $sourceADGroups.Location = New-Object System.Drawing.Point(90,200)
            $sourceADGroups.Size = New-Object System.Drawing.Size(150,120)
            $sourceADGroups.ReadOnly = $true
            $form.Controls.Add($sourceADGroups)
        
        $sourceGroupBox = New-Object System.Windows.Forms.GroupBox
            $sourceGroupBox.Location = New-Object System.Drawing.Size(80,30)
            $sourceGroupBox.size = New-Object System.Drawing.Size(170,300)
            $sourceGroupBox.text = "SOURCE"
            $form.Controls.Add($sourceGroupBox)

        # DESTINATION MACHINE INFORMATION
        $destText = New-Object System.Windows.Forms.TextBox
            $destText.Location = New-Object System.Drawing.Point(280,50)
            $destText.Size = New-Object System.Drawing.Size(150,20)
            $form.Controls.Add($destText)
        
        $destSubmit = New-Object System.Windows.Forms.Button
            $destSubmit.Location = New-Object System.Drawing.Point(320,75)
            $destSubmit.Size = New-Object System.Drawing.Size(75,23)
            $destSubmit.Text = 'Submit'
            $form.Controls.Add($destSubmit)
            $destSubmit.Add_Click($destLookup)
        
        $destSerial = New-Object System.Windows.Forms.TextBox
            $destSerial.Location = New-Object System.Drawing.Point(280,110)
            $destSerial.Size = New-Object System.Drawing.Size(150,20)
            $destSerial.ReadOnly = $true
            $form.Controls.Add($destSerial)
        
        $destIP = New-Object System.Windows.Forms.TextBox
            $destIP.Location = New-Object System.Drawing.Point(280,140)
            $destIP.Size = New-Object System.Drawing.Size(150,20)
            $destIP.ReadOnly = $true
            $form.Controls.Add($destIP)
        
        $destMAC = New-Object System.Windows.Forms.TextBox
            $destMAC.Location = New-Object System.Drawing.Point(280,170)
            $destMAC.Size = New-Object System.Drawing.Size(150,20)
            $destMAC.ReadOnly = $true
            $form.Controls.Add($destMAC)
        
        $destADGroups = New-Object System.Windows.Forms.TextBox
            $destADGroups.Multiline = $true
            $destADGroups.Scrollbars = "Vertical"
            $destADGroups.Location = New-Object System.Drawing.Point(280,200)
            $destADGroups.Size = New-Object System.Drawing.Size(150,120)
            $destADGroups.ReadOnly = $true
            $form.Controls.Add($destADGroups)
        
        $destGroupBox = New-Object System.Windows.Forms.GroupBox
            $destGroupBox.Location = New-Object System.Drawing.Size(270,30)
            $destGroupBox.size = New-Object System.Drawing.Size(170,300)
            $destGroupBox.text = "DESTINATION"
            $form.Controls.Add($destGroupBox)

        # AD MIGRATION BUTTON
        $migrateADGroupsButton = New-Object System.Windows.Forms.Button
            $migrateADGroupsButton.Location = New-Object System.Drawing.Point(90,340)
            $migrateADGroupsButton.Size = New-Object System.Drawing.Size(340,23)
            $migrateADGroupsButton.Text = ">>>> Transfer Source AD Groups to Destination >>>>"
            $migrateADGroupsButton.Enabled = $false
            $form.Controls.Add($migrateADGroupsButton)
            $migrateADGroupsButton.Add_Click($migrateADGroups)

        # PROFILE MIGRATION SECTION
        $profileMigrationButton = New-Object System.Windows.Forms.Button
            $profileMigrationButton.Location = New-Object System.Drawing.Point(90,370)
            $profileMigrationButton.Size = New-Object System.Drawing.Size(340,23)
            $profileMigrationButton.Text = "Open Profile Migration Window"
            $profileMigrationButton.Enabled = $false
            $form.Controls.Add($profileMigrationButton)
            $profileMigrationButton.Add_Click($launchProfileMigration)

        # HOSTMASTER SECTION
        $hostmasterText = New-Object System.Windows.Forms.TextBox
            $hostmasterText.Multiline = $true
            $hostmasterText.Scrollbars = "Vertical"
            $hostmasterText.Location = New-Object System.Drawing.Size(40,440)
            $hostmasterText.Size = New-Object System.Drawing.Size(400,80)
            $hostmasterText.ReadOnly = $true
            $form.Controls.Add($hostmasterText)
        
        $hostmasterButton1 = New-Object System.Windows.Forms.Button
            $hostmasterButton1.Location = New-Object System.Drawing.Point(50,540)
            $hostmasterButton1.Size = New-Object System.Drawing.Size(180,23)
            $hostmasterButton1.Text = "Update Existing DNS"
            $hostmasterButton1.Enabled = $false
            $form.Controls.Add($hostmasterButton1)
            $hostmasterButton1.Add_Click($hostmasterGenerateOldDNS)
        
        $hostmasterButton2 = New-Object System.Windows.Forms.Button
            $hostmasterButton2.Location = New-Object System.Drawing.Point(250,540)
            $hostmasterButton2.Size = New-Object System.Drawing.Size(180,23)
            $hostmasterButton2.Text = "Replace Existing DNS"
            $hostmasterButton2.Enabled = $false
            $form.Controls.Add($hostmasterButton2)
            $hostmasterButton2.Add_Click($hostmasterGenerateNewDNS)
        
        $hostmasterButton3 = New-Object System.Windows.Forms.Button
            $hostmasterButton3.Location = New-Object System.Drawing.Point(150,570)
            $hostmasterButton3.Size = New-Object System.Drawing.Size(180,23)
            $hostmasterButton3.Text = "Copy to Clipboard"
            $hostmasterButton3.Enabled = $false
            $form.Controls.Add($hostmasterButton3)
            $hostmasterButton3.Add_Click($hostmasterCopyToClip)
        
        $hostmasterGroupBox = New-Object System.Windows.Forms.GroupBox
            $hostmasterGroupBox.Location = New-Object System.Drawing.Size(30,420)
            $hostmasterGroupBox.size = New-Object System.Drawing.Size(420,110)
            $hostmasterGroupBox.text = "FOR HOSTMASTER"
            $form.Controls.Add($hostmasterGroupBox)

        # FORM CONTROLS
        $buttonClear = New-Object System.Windows.Forms.Button
            $buttonClear.Location = New-Object System.Drawing.Size(200,620)
            $buttonClear.Size = New-Object System.Drawing.Size(75,23)
            $buttonClear.Text = "Clear"
            $form.Controls.Add($buttonClear)
            $buttonClear.Add_Click($clearForm)
        
        #endregion
        
        
        ###########################################
        #region PROFILE MIGRATION FORM
        ###########################################
        
        # WINDOW INITIALIZATION
        $form2 = New-Object System.Windows.Forms.Form
            $form2.Text = "Profile Migration Tool"
            $form2.Size = New-Object System.Drawing.Size(400,300)
            $form2.StartPosition = "CenterScreen"
            $form2.FormBorderStyle = "Fixed3D"
            $form2.MaximizeBox = $false
            $form2.TopMost = $true
        
        # SIDEBAR LABELS
        $sourceMachineLabel = New-Object System.Windows.Forms.Label
            $sourceMachineLabel.Location = New-Object System.Drawing.Point(20,25)
            $sourceMachineLabel.Size = New-Object System.Drawing.Size(150,20)
            $sourceMachineLabel.Text = "Source:"
            $form2.Controls.Add($sourceMachineLabel)
        
        $destMachineLabel = New-Object System.Windows.Forms.Label
            $destMachineLabel.Location = New-Object System.Drawing.Point(20,75)
            $destMachineLabel.Size = New-Object System.Drawing.Size(150,20)
            $destMachineLabel.Text = "Destination:"
            $form2.Controls.Add($destMachineLabel)
        
        $accountLabel = New-Object System.Windows.Forms.Label
            $accountLabel.Location = New-Object System.Drawing.Point(20,125)
            $accountLabel.Size = New-Object System.Drawing.Size(150,20)
            $accountLabel.Text = "User:"
            $form2.Controls.Add($accountLabel)

        # TEXT FIELDS
        $sourceMachineText = New-Object System.Windows.Forms.TextBox
            $sourceMachineText.Location = New-Object System.Drawing.Point(180,20)
            $sourceMachineText.Size = New-Object System.Drawing.Size(180,20)
            $form2.Controls.Add($sourceMachineText)
        
        $destMachineText = New-Object System.Windows.Forms.TextBox
            $destMachineText.Location = New-Object System.Drawing.Point(180,70)
            $destMachineText.Size = New-Object System.Drawing.Size(180,20)
            $form2.Controls.Add($destMachineText)
        
        $accountText = New-Object System.Windows.Forms.TextBox
            $accountText.Location = New-Object System.Drawing.Point(180,120)
            $accountText.Size = New-Object System.Drawing.Size(180,20)
            $form2.Controls.Add($accountText)

        # BUTTONS
        $profileMigrationSubmit = New-Object System.Windows.Forms.Button
            $profileMigrationSubmit.Location = New-Object System.Drawing.Point(130,210)
            $profileMigrationSubmit.Size = New-Object System.Drawing.Size(120,23)
            $profileMigrationSubmit.Text = "Setup USMT"
            $form2.Controls.AddRange(@($profileMigrationSubmit))
            $profileMigrationSubmit.Add_Click($configureUSMT)
        
        # SUCCESS LABEL
        $successLabel = New-Object System.Windows.Forms.Label
            $successLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
            $successLabel.Location = New-Object System.Drawing.Point(90,160)
            $successLabel.Size = New-Object System.Drawing.Size(200,40)
            $successLabel.Text = "Migration command sent.`r`nYou may now close this window."
            $successLabel.Visible = $false
            $form2.Controls.Add($successLabel)
        
        #endregion
        
        
        ###########################################
        #region PROCESS NOTIFICATION
        ###########################################
        
        # FORM PARAMETERS
        $processNotification = New-Object System.Windows.Forms.Form
            $processNotification.Text = ""
            $processNotification.Size = New-Object System.Drawing.Size(400,200)
            $processNotification.StartPosition = "CenterScreen"
            $processNotification.FormBorderStyle = "Fixed3D"
            $processNotification.MaximizeBox = $false
            $processNotification.TopMost = $true

        # LABELS
        $processNotificationLabel = New-Object System.Windows.Forms.Label
            $processNotificationLabel.Location = New-Object System.Drawing.Point(20,0)
            $processNotificationLabel.Size = New-Object System.Drawing.Size(350,120)
            $processNotificationLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
            $processNotificationLabel.Text = ""
            $processNotification.Controls.Add($processNotificationLabel)

        # BUTTONS
        $processNotificationButton = New-Object System.Windows.Forms.Button
            $processNotificationButton.Location = New-Object System.Drawing.Point(130,120)
            $processNotificationButton.Size = New-Object System.Drawing.Size(120,23)
            $processNotificationButton.Text = "OK"
            $processNotification.Controls.AddRange(@($processNotificationButton))
            $processNotificationButton.Add_Click($processNotificationAcknowledge)
        
        #endregion

        ###########################################
        #region DISPLAY FORM
        ###########################################
        
        # RENDER FORM
        $form.ShowDialog()
        
        #endregion
    }

    ###########################################
    #region EXIT
    ###########################################

    End {
        $form.Dispose()
        $form2.Dispose()
        $processNotification.Dispose()
        Set-Location "$env:SystemDrive\"
        
        Write-Host "$scriptName closed."
    }

    #endregion
}

###########################################
# USMT ASSOCIATION
#
# Creates a USMT association in SCCM and
# joins workstation to corresponding
# AD groups, if applicable.
###########################################

function New-USMTAssociation {
    [CmdletBinding()]
    Param
    (
        [Parameter(Mandatory=$true, ValueFromPipelineByPropertyName=$true, Position=0)]
        [string]
        $CaptureComputer,
        [Parameter(Mandatory=$true, ValueFromPipelineByPropertyName=$true, Position=1)]
        [string]
        $RestoreComputer,
        [Parameter(ValueFromPipelineByPropertyName=$true, Position=2)]
        [string[]]
        $User,
        [ValidateSet("CaptureAndRestoreSpecifiedUserAccounts", "CaptureAndRestoreAllUserAccounts")]
        [string]
        $MigrationBehavior = "CaptureAndRestoreSpecifiedUserAccounts"
    )
    Begin {
        $Domain = (Get-ADDomain).NetBIOSName
    }
    Process {
		  if ($User) {
			  $ArrayofUsers = @()
			  foreach ($u in $User) {
				  $ArrayofUsers += "$Domain\$u"
			  }
        New-CMComputerAssociation -SourceComputer $CaptureComputer -DestinationComputer $RestoreComputer -MigrationUserName $ArrayofUsers -MigrationBehavior $MigrationBehavior -Verbose
		  } else {
			  New-CMComputerAssociation -SourceComputer $CaptureComputer -DestinationComputer $RestoreComputer -MigrationBehavior CaptureAndRestoreAllUserAccounts -Verbose
		  }
      # Check for USMT Capture AD group...
      if (Get-ADGroup -Filter "SamAccountName -eq 'USMT Capture'") {
        Add-ADGroupMember "USMT Capture" "$CaptureComputer$" -Verbose
      }
      # Check for USMT Restore AD group...
      if (Get-ADGroup -Filter "SamAccountName -eq 'USMT Restore'") {
        Add-ADGroupMember "USMT Restore" "$RestoreComputer$" -Verbose
      }
    }
    End {
    }
}
