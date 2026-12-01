& {
    $ErrorActionPreference = 'Stop'

    $RegistryPath = 'Software\Microsoft\Office\16.0\Outlook\AutoDiscover'

    $Values = @(
        'ExcludeExplicitO365Endpoint'
        'DisableAutodiscoverV2Service'
    )

    # Enumerate existing non-system user profiles.
    $Profiles = @(
        Get-CimInstance -ClassName Win32_UserProfile |
            Where-Object {
                -not $_.Special -and
                $_.SID -and
                $_.LocalPath -and
                (Test-Path -LiteralPath $_.LocalPath)
            } |
            Sort-Object LastUseTime -Descending
    )

    if ($Profiles.Count -eq 0) {
        throw 'No eligible user profiles were found.'
    }

    # Display the user selection menu.
    Write-Host ''
    Write-Host ('=' * 60) -ForegroundColor Cyan
    Write-Host ' Outlook Autodiscover Registry Remediation' -ForegroundColor Cyan
    Write-Host ('=' * 60) -ForegroundColor Cyan
    Write-Host ''
    Write-Host "Computer: $env:COMPUTERNAME"
    Write-Host 'Available user profiles:'
    Write-Host ''

    for ($i = 0; $i -lt $Profiles.Count; $i++) {
        $Profile = $Profiles[$i]
        $SID = $Profile.SID

        try {
            $Account = (
                [System.Security.Principal.SecurityIdentifier]::new($SID)
            ).Translate(
                [System.Security.Principal.NTAccount]
            ).Value
        }
        catch {
            $Account = Split-Path $Profile.LocalPath -Leaf
        }

        $Loaded = Test-Path -LiteralPath "Registry::HKEY_USERS\$SID"

        $HiveStatus = if ($Loaded) {
            'Loaded'
        } else {
            'Unloaded'
        }

        $Color = if ($Loaded) {
            'Green'
        } else {
            'Yellow'
        }

        Write-Host "[$($i + 1)] $Account" -ForegroundColor White
        Write-Host "    Profile:   $($Profile.LocalPath)"
        Write-Host "    SID:       $SID"
        Write-Host "    Hive:      $HiveStatus" -ForegroundColor $Color
        Write-Host "    Last Used: $($Profile.LastUseTime)"
        Write-Host ''
    }

    Write-Host '[A] Apply to ALL listed user profiles' -ForegroundColor Yellow
    Write-Host '[Q] Quit without making changes'
    Write-Host ''

    # Prompt until a valid selection is provided.
    while ($true) {
        $Selection = (Read-Host 'Select user profile(s)').Trim()

        if ($Selection -eq 'Q') {
            Write-Host 'Cancelled. No changes were made.' -ForegroundColor Yellow
            return
        }

        if ($Selection -eq 'A') {
            $SelectedProfiles = @($Profiles)
            break
        }

        $Indices = @()
        $Valid = $true

        foreach ($Entry in ($Selection -split ',')) {
            $Number = 0

            if (
                -not [int]::TryParse($Entry.Trim(), [ref]$Number) -or
                $Number -lt 1 -or
                $Number -gt $Profiles.Count
            ) {
                $Valid = $false
                break
            }

            $Indices += ($Number - 1)
        }

        if ($Valid -and $Indices.Count -gt 0) {
            $SelectedProfiles = @(
                $Indices |
                    Sort-Object -Unique |
                    ForEach-Object { $Profiles[$_] }
            )

            break
        }

        Write-Host 'Invalid selection. Please try again.' -ForegroundColor Red
    }

    # Confirm the selected profiles.
    Write-Host ''
    Write-Host 'Selected user profiles:' -ForegroundColor Cyan

    foreach ($Profile in $SelectedProfiles) {
        Write-Host "  $($Profile.LocalPath)"
    }

    Write-Host ''
    Write-Host 'The following DWORD values will be set to 1:'

    foreach ($Name in $Values) {
        Write-Host "  $Name"
    }

    Write-Host ''
    $Confirmation = Read-Host 'Proceed with remediation? (Y/N)'

    if ($Confirmation.Trim() -ne 'Y') {
        Write-Host 'Cancelled. No changes were made.' -ForegroundColor Yellow
        return
    }

    # Process each selected user profile.
    $Results = foreach ($Profile in $SelectedProfiles) {
        $SID = $Profile.SID
        $ProfilePath = $Profile.LocalPath
        $HiveName = $SID
        $MountedByScript = $false
        $Failure = $null
        $Method = 'Not completed'
        $RegistryKey = $null

        Write-Host ''
        Write-Host "Processing: $ProfilePath" -ForegroundColor Cyan

        try {
            $HivePath = "Registry::HKEY_USERS\$SID"

            # Mount the hive if the user is signed out.
            if (-not (Test-Path -LiteralPath $HivePath)) {
                $NTUserDat = Join-Path $ProfilePath 'NTUSER.DAT'

                if (-not (Test-Path -LiteralPath $NTUserDat)) {
                    throw "NTUSER.DAT not found: $NTUserDat"
                }

                $HiveName = "OutlookFix_$([guid]::NewGuid().ToString('N'))"

                Write-Host '  Loading offline registry hive...'

                & reg.exe load "HKU\$HiveName" $NTUserDat | Out-Null

                if ($LASTEXITCODE -ne 0) {
                    throw "Registry hive load failed. Exit code: $LASTEXITCODE"
                }

                $MountedByScript = $true
                $Method = 'Offline hive'
            }
            else {
                Write-Host '  Using existing loaded registry hive...'
                $Method = 'Loaded hive'
            }

            # Create or open the Outlook registry key.
            $RegistryKey = [Microsoft.Win32.Registry]::Users.CreateSubKey(
                "$HiveName\$RegistryPath"
            )

            if ($null -eq $RegistryKey) {
                throw 'Unable to create or open the Outlook registry key.'
            }

            # Apply the registry values.
            foreach ($Name in $Values) {
                $RegistryKey.SetValue(
                    $Name,
                    1,
                    [Microsoft.Win32.RegistryValueKind]::DWord
                )

                Write-Host "  Applied: $Name = 1"
            }

            # Verify the registry values and types.
            foreach ($Name in $Values) {
                if (
                    $RegistryKey.GetValue($Name) -ne 1 -or
                    $RegistryKey.GetValueKind($Name) -ne
                        [Microsoft.Win32.RegistryValueKind]::DWord
                ) {
                    throw "Verification failed for $Name"
                }

                Write-Host "  Verified: $Name = 1 (DWORD)" -ForegroundColor Green
            }

            $RegistryKey.Flush()
        }
        catch {
            $Failure = $_.Exception.Message
            Write-Host "  ERROR: $Failure" -ForegroundColor Red
        }
        finally {
            # Release registry handles before unloading.
            if ($null -ne $RegistryKey) {
                $RegistryKey.Dispose()
                $RegistryKey = $null
            }

            # Unload only hives mounted by this script.
            if ($MountedByScript) {
                Write-Host '  Unloading temporary registry hive...'

                try {
                    & reg.exe unload "HKU\$HiveName" | Out-Null

                    if ($LASTEXITCODE -ne 0) {
                        throw "Registry hive unload failed: HKU\$HiveName"
                    }
                }
                catch {
                    $Failure = "$Failure $($_.Exception.Message)".Trim()
                }
            }
        }

        if ($Failure) {
            Write-Host '  Status: FAILED' -ForegroundColor Red
        }
        else {
            Write-Host '  Status: SUCCESS' -ForegroundColor Green
        }

        [PSCustomObject]@{
            Profile = $ProfilePath
            SID     = $SID
            Method  = $Method
            Status  = if ($Failure) { 'FAILED' } else { 'SUCCESS' }
            Error   = $Failure
        }
    }

    # Display the final summary.
    $Succeeded = @(
        $Results | Where-Object { $_.Status -eq 'SUCCESS' }
    )

    $Failed = @(
        $Results | Where-Object { $_.Status -eq 'FAILED' }
    )

    Write-Host ''
    Write-Host ('=' * 60) -ForegroundColor Cyan
    Write-Host ' Remediation Summary' -ForegroundColor Cyan
    Write-Host ('=' * 60) -ForegroundColor Cyan

    $Results | Format-Table Profile, Method, Status -AutoSize

    Write-Host "Profiles selected: $($SelectedProfiles.Count)"
    Write-Host "Successful:        $($Succeeded.Count)" -ForegroundColor Green
    Write-Host "Failed:            $($Failed.Count)" -ForegroundColor Red

    if ($Failed.Count -gt 0) {
        $Failed | Format-List Profile, SID, Error
        throw "Remediation failed for $($Failed.Count) profile(s)."
    }

    Write-Host ''
    Write-Host 'Outlook remediation completed successfully.' -ForegroundColor Green
    Write-Host 'Please have affected users restart Outlook.'
}

