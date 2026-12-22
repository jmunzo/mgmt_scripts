# Attempts to detect and create a backup of all OpenRefine workspaces, as defined by -
# https://openrefine.org/docs/manual/installing#installing-or-upgrading
#
# Backups are stored at the specified location as compressed archives.
# Each backup features the associated username and timestamp of when backup occurred.

function Backup-OpenRefine {
    param (
        [string]$Path = "C:\Backups\OpenRefine"
    )
    
    $ErrorActionPreference = "Stop"
    $Timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
    $BackupDest = Join-Path -Path $Path -ChildPath $Timestamp
    
    # Check if OpenRefine or Java is currently running, to avoid locked/corrupt project files
    $RunningRefine = Get-CimInstance Win32_Process -Filter "Name LIKE 'java%.exe' OR Name LIKE '%refine%.exe'" |
        Where-Object { $_.CommandLine -match "openrefine|butterfly" }
    
    if ($RunningRefine) {
        Write-Error "OpenRefine or Java is running. Backing up active workspaces may result in incomplete files. Close them before running."
        exit 1
    }
    
    # Gather all real user profile directories from the Windows Registry
    $ProfileListPath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList"
    $UserProfiles = Get-ChildItem -Path $ProfileListPath | ForEach-Object {
        $Props = Get-ItemProperty -Path $_.PSPath
        # Filter for standard local/domain user SIDs
        if ($_.PSChildName -match "^S-1-5-21-" -and (Test-Path $Props.ProfileImagePath)) {
            [PSCustomObject]@{
                Username    = Split-Path -Path $Props.ProfileImagePath -Leaf
                ProfilePath = $Props.ProfileImagePath
            }
        }
    }
    
    # Scan for default and custom OpenRefine workspace directories
    $DetectedWorkspaces = @()
    
    foreach ($User in $UserProfiles) {
        # Standard Windows paths, per OpenRefine documentation
        $CandidatePaths = @(
            (Join-Path $User.ProfilePath "AppData\Roaming\OpenRefine"),
            (Join-Path $User.ProfilePath "AppData\Local\OpenRefine"),
            (Join-Path $User.ProfilePath "OpenRefine")
        )
    
        foreach ($Path in $CandidatePaths) {
            # Verify it exists and contains actual OpenRefine workspace markers (workspace.json or *.project folders)
            if (Test-Path -Path $Path -PathType Container) {
                $HasWorkspaceData = (Test-Path (Join-Path $Path "workspace.json")) -or (Get-ChildItem -Path $Path -Directory -Filter "*.project" -ErrorAction SilentlyContinue)
                if ($HasWorkspaceData) {
                    $DetectedWorkspaces += [PSCustomObject]@{
                        Owner = $User.Username
                        Path  = $Path
                    }
                }
            }
        }
    }
    
    # Also check for custom data_dir overrides in common installation folders...
    $ConfigSearchRoots = @("C:\Program Files", "C:\Program Files (x86)", "C:\OpenRefine", "C:\Tools")
    $UserProfiles | ForEach-Object { $ConfigSearchRoots += $_.ProfilePath }
    
    $IniFiles = Get-ChildItem -Path $ConfigSearchRoots -Include "openrefine.l4j.ini", "refine.ini" -Recurse -Depth 3 -ErrorAction SilentlyContinue
    foreach ($Ini in $IniFiles) {
        $Match = Select-String -Path $Ini.FullName -Pattern 'refine\.data_dir\s*=\s*"?([^"\r\n]+)"?'
        if ($Match) {
            $CustomPath = $Match.Matches[0].Groups[1].Value.Trim()
            if ((Test-Path $CustomPath) -and ($DetectedWorkspaces.Path -notcontains $CustomPath)) {
                $DetectedWorkspaces += [PSCustomObject]@{
                    Owner = "CustomConfig"
                    Path  = $CustomPath
                }
            }
        }
    }
    
    # If nothing found, end...
    if ($DetectedWorkspaces.Count -eq 0) {
        Write-Output "No OpenRefine workspace directories were found on this machine."
        exit 0
    }
    
    # Otherwise, start the backup...
    New-Item -Path $BackupDest -ItemType Directory -Force | Out-Null
    Write-Output "Found $($DetectedWorkspaces.Count) workspace(s). Backing up to: $BackupDest`n"
    
    foreach ($Ws in $DetectedWorkspaces) {
        $FolderType = Split-Path -Path (Split-Path -Path $Ws.Path -Parent) -Leaf
        $ArchiveName = "$($Ws.Owner)_$($FolderType)_OpenRefine.zip"
        $ArchivePath = Join-Path -Path $BackupDest -ChildPath $ArchiveName
    
        Write-Output "Backing up [$($Ws.Owner)] $($Ws.Path) -> $ArchiveName"
        
        try {
            Compress-Archive -Path "$($Ws.Path)\*" -DestinationPath $ArchivePath -CompressionLevel Optimal -Force
        }
        catch {
            Write-Error "Failed to back up $($Ws.Path): $_"
            exit 1
        }
    }
    
    Write-Output "`nBackup complete."
}
