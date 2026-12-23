###########################################
# DEPLOY SCCM APPLICATION
#
# GUI tool to rapidly deploy an SCCM
# application to a target workstation.
# Creates a temporary collection, stuffs
# the computer inside and deploys the
# application to the collection.
#
# Temporary deployments are contained in
# a Temporary Deployments CMFolder and
# can be deleted later.
#
###########################################

 function Start-DeploySCCMApplication {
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
        
        $scriptName = "DEPLOY SCCM APPLICATION"
        $verNumber = "1.0.4"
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
        #region FORM FUNCTIONS
        ###########################################
        
        # POPULATE LIST BOX
        function populateListBox {            
            # Grab successful workstations from the migration collection
            $appAvailable = Get-CMApplication -Fast | Sort-Object LocalizedDisplayName | Select-Object LocalizedDisplayName
        
            foreach ($value in $appAvailable.LocalizedDisplayName) {
                [void] $listBox.Items.Add("$value")
                $listBox.Refresh()
            }
        
            if ($listBox.Items.Count -gt 0) {
                # Show the button

            } else {
                # Allow user to refresh again
                $successLabel.Text = "No applications found...`n`rPlease try again."
                $successLabel.Refresh()
            }
        }
      
        # DESTINATION MACHINE LOOKUP
        $destLookup = {
            
            if ($destText.Text -ne "") {
                # Deactivate Button and Field
                $destText.ReadOnly = $true
                $destSubmit.Enabled = $false
        
                # Set the variables and look up the machine
                $destLookupName = $destText.Text
                $destLookupSerial = ((Get-CimInstance Win32_BIOS -ComputerName $destLookupName).SerialNumber | Out-String)
                $destIPs = (Get-CMResource -ResourceId (Get-CMDevice -Name $destLookupName).ResourceID -Fast).IPAddresses

                # Check if Destination is valid...
                if (($destLookupSerial -ne "") -and ($destIPs.Count -ge 1))
                {
                    # Enable Utilities
                    populateListBox
                    $installAppButton.Enabled = $true
                    $clearButton.Enabled = $true
                    
                    $findLabel.Text = "Communication with $destLookupName successful!`n`rSelect an application to install."
                    $findLabel.Refresh()
                }
                else 
                {
                    # Throw Error
                    $destText.ReadOnly = $false
                    $destSubmit.Enabled = $true

                    $findLabel.Text = "Workstation not found...  Please try again."
                    $findLabel.Refresh()
                }
            }
        }

        # INSTALL APPLICATION
        $installApplication = {
            $targetApp = $listBox.SelectedItem
            $targetComp = $destText.Text

            $installAppButton.Enabled = $false
            $clearButton.Enabled = $false
            $successLabel.Text = "Attempting installation of $targetApp on $targetComp ..."

            Install-SCCMApplication -ApplicationName $targetApp -ComputerName $targetComp -SiteCode ${SiteCode}

            $successLabel.Text = "Installation request for $targetApp on $targetComp successful!"

            $clearButton.Enabled = $true
        }

        # CLEAR WINDOW
        $clearWindow = {
            $destText.Text = ""; $destText.Refresh()
            $findLabel.Text = ""; $findLabel.Refresh()
            $successLabel.Text = ""; $successLabel.Refresh()
            $listBox.Items.Clear()
            $destText.ReadOnly = $false
            $destSubmit.Enabled = $true
            $installAppButton.Enabled = $false
            $clearButton.Enabled = $false
        }

        #endregion
        
        
        ###########################################
        #region PROCESS NOTIFICATION FUNCTIONS
        ###########################################
        
        # ABOUT FUNCTIONS
        $showAbout = {
        
            $processNotification.Text = "About"
            $processNotificationLabel.Text = $scriptName + " - v" + $verNumber + "`n`r`n`r$devName`n`r$orgName`n`r$devEmail"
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
        #region FORM CONFIGURATION
        ###########################################
        
        # FORM PARAMETERS
        $form = New-Object System.Windows.Forms.Form
            $form.Text = $scriptName + " - v" + $verNumber
            $form.Size = New-Object System.Drawing.Size(450,420)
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
        
        # FIELDS & LABELS
        $destLabel = New-Object System.Windows.Forms.Label
            $destLabel.Location = New-Object System.Drawing.Point(40,58)
            $destLabel.Size = New-Object System.Drawing.Size(40,23)
            $destLabel.Text = "Name:"
            $form.Controls.Add($destLabel)
        
        $destText = New-Object System.Windows.Forms.TextBox
            $destText.Location = New-Object System.Drawing.Point(90,55)
            $destText.Size = New-Object System.Drawing.Size(155,23)
            $destText.Text = ""
            $form.Controls.Add($destText)
        
        $listBox = New-Object System.Windows.Forms.ListBox
            $listBox.Location = New-Object System.Drawing.Point(30,150)
            $listBox.Size = New-Object System.Drawing.Size(380,160)
            $listBox.Height = 120
            $form.Controls.Add($listBox)
        
        $successLabel = New-Object System.Windows.Forms.Label
            $successLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
            $successLabel.Location = New-Object System.Drawing.Point(10,310)
            $successLabel.Size = New-Object System.Drawing.Size(400,30)
            $successLabel.Text = ""
            $successLabel.Visible = $true
            $form.Controls.Add($successLabel)

        $findLabel = New-Object System.Windows.Forms.Label
            $findLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
            $findLabel.Location = New-Object System.Drawing.Point(10,100)
            $findLabel.Size = New-Object System.Drawing.Size(400,30)
            $findLabel.Text = ""
            $findLabel.Visible = $true
            $form.Controls.Add($findLabel)
        
        # BUTTONS
        $destSubmit = New-Object System.Windows.Forms.Button
            $destSubmit.Location = New-Object System.Drawing.Point(280,55)
            $destSubmit.Size = New-Object System.Drawing.Size(125,23)
            $destSubmit.Text = "Submit"
            $destSubmit.Enabled = $true
            $form.Controls.Add($destSubmit)
            $destSubmit.Add_Click($destLookup)
        
        $installAppButton = New-Object System.Windows.Forms.Button
            $installAppButton.Location = New-Object System.Drawing.Point(150,270)
            $installAppButton.Size = New-Object System.Drawing.Size(125,23)
            $installAppButton.Text = "Install Application"
            $installAppButton.Enabled = $false
            $form.Controls.Add($installAppButton)
            $installAppButton.Add_Click($installApplication)

        $clearButton = New-Object System.Windows.Forms.Button
            $clearButton.Location = New-Object System.Drawing.Point(160,350)
            $clearButton.Size = New-Object System.Drawing.Size(100,23)
            $clearButton.Text = "Clear"
            $clearButton.Enabled = $false
            $form.Controls.Add($clearButton)
            $clearButton.Add_Click($clearWindow)
        
        # GROUPBOXES
        $avGroupBox = New-Object System.Windows.Forms.GroupBox
            $avGroupBox.Location = New-Object System.Drawing.Point(20,130)
            $avGroupBox.size = New-Object System.Drawing.Size(400,170)
            $avGroupBox.text = "Applications"
            $form.Controls.Add($avGroupBox)

         $compGroupBox = New-Object System.Windows.Forms.GroupBox
            $compGroupBox.Location = New-Object System.Drawing.Point(20,30)
            $compGroupBox.size = New-Object System.Drawing.Size(400,60)
            $compGroupBox.text = "Target Workstation"
            $form.Controls.Add($compGroupBox)
        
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
        $processNotification.Dispose()
        Set-Location "$env:SystemDrive\"

        Write-Host "$scriptName closed."
    }

    #endregion
}

###########################################
# INSTALL SCCM APPLICATION
#
# Helper function to generate a temporary
# deployment collection, add computers,
# and deploy an application against that
# temporary collection.
#
###########################################

function Install-SCCMApplication {
    [CmdletBinding(DefaultParameterSetName='ByComputerName')]
    Param
    (
        [Parameter(Mandatory = $true, ParameterSetName = 'ByComputerName', Position=0)]
        [string[]]
        $ComputerName,
        [Parameter(Mandatory = $true, ParameterSetName = 'ByCollectionName', Position=0)]
        [string]
        $CollectionName,
        [Parameter(Mandatory=$true, Position=1)]
        [string]
        $ApplicationName,
        [Parameter(Mandatory=$true, Position=2)]
        [string]
        $SiteCode
    )

    Begin {
    }
    Process {
        if ($ComputerName){
            $RandomId = Get-Random
            $NewCollectionName = "$ApplicationName Temporary Deployment $RandomId"
            New-CMCollection -Name $NewCollectionName -CollectionType Device -LimitingCollectionName "All Workstations"

	        $CollectionID = (Get-CMCollection -Name $NewCollectionName).CollectionID

            # Folder for Temp Deployments
            if (!(Test-Path -Path "${SiteCode}:\DeviceCollection\Temporary Deployments")) {
                New-CMFolder -ParentFolderPath "${SiteCode}:\DeviceCollection" -Name "Temporary Deployments" | Out-Null
            }
	        Move-CMObject -ObjectId $CollectionID -FolderPath "${SiteCode}:\DeviceCollection\Temporary Deployments" -Verbose

            foreach ($c in $ComputerName) { 
                Add-CMDeviceCollectionDirectMembershipRule -CollectionName $NewCollectionName -ResourceId (Get-CMDevice -name $c).ResourceID -Verbose
            }
        }
        else {
            $NewCollectionName = $CollectionName
            $ComputerName = (Get-CMCollectionMember -CollectionName $NewCollectionName).Name
        }

        # Kick off the deployment
        Start-CMApplicationDeployment -CollectionName $NewCollectionName -Name $ApplicationName -DeployAction Install -DeployPurpose Required -UserNotification DisplayAll -TimeBaseOn LocalTime -DeadlineDateTime (Get-Date) -OverrideServiceWindow $true -Verbose

        # Hang out for a bit...
        foreach ($timer in 30..0){
            Start-Sleep -Seconds 1
            Write-Progress -Activity "Deploying..." -SecondsRemaining $timer
        }

        # Machine eval cycle...  three times should do it.
        $x = 0
        while ($x -lt 3) {
            Invoke-WmiMethod -ComputerName $ComputerName -Namespace root\ccm -Class SMS_CLIENT -Name TriggerSchedule "{00000000-0000-0000-0000-000000000121}" -Verbose
            Invoke-WmiMethod -ComputerName $ComputerName -Namespace root\ccm -Class SMS_CLIENT -Name TriggerSchedule "{00000000-0000-0000-0000-000000000021}" -Verbose
            Start-Sleep -Seconds 20
            $x = $x + 1
        }
    }
    End {
    }
}
