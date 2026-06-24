[CmdletBinding()]
param(
    [string]$LinkedInUrl = 'https://www.linkedin.com/feed/',
    [string]$JobChromeUserDataDir = 'F:\study\projects\resumeLinkedinSender\runtime\job\chrome-profile2-rd',
    [string[]]$ChromiumUserDataDirs = @(),
    [string[]]$ChromiumExecutablePaths = @(),
    [string]$FirefoxExecutablePath = '',
    [string[]]$FirefoxProfileDirs = @(),
    [string]$BrowserCommand = '',
    [switch]$DryRun
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function Test-IsCDrivePath {
    param([string]$Path)

    if ([string]::IsNullOrWhiteSpace($Path)) {
        return $false
    }

    try {
        $full = [System.IO.Path]::GetFullPath($Path)
        return $full.StartsWith('C:\', [System.StringComparison]::OrdinalIgnoreCase)
    } catch {
        return $Path -match '^[cC]:\\'
    }
}

function Assert-NotCDrivePath {
    param(
        [string]$Path,
        [string]$Name
    )

    if (Test-IsCDrivePath $Path) {
        throw "$Name points to C drive, which is forbidden for this portable script: $Path"
    }
}

function Resolve-Executable {
    param([string[]]$Candidates)

    foreach ($candidate in $Candidates) {
        if ([string]::IsNullOrWhiteSpace($candidate)) {
            continue
        }
        Assert-NotCDrivePath $candidate 'Browser executable'
        if (Test-Path -LiteralPath $candidate -PathType Leaf) {
            return $candidate
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($BrowserCommand)) {
        $cmd = Get-Command $BrowserCommand -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cmd -and -not [string]::IsNullOrWhiteSpace([string]$cmd.Path)) {
            Assert-NotCDrivePath ([string]$cmd.Path) 'BrowserCommand'
            return [string]$cmd.Path
        }
    }

    return $null
}

function Test-ChromiumProfileDirectory {
    param(
        [string]$UserDataDir,
        [string]$ProfileDirectory
    )

    if ([string]::IsNullOrWhiteSpace($ProfileDirectory)) {
        return $false
    }
    if ($ProfileDirectory.Trim() -ne $ProfileDirectory -or $ProfileDirectory -like '-*') {
        return $false
    }
    if ($ProfileDirectory.IndexOfAny([System.IO.Path]::GetInvalidFileNameChars()) -ge 0) {
        return $false
    }

    $profilePath = Join-Path $UserDataDir $ProfileDirectory
    return (
        (Test-Path -LiteralPath $profilePath -PathType Container) -and
        (Test-Path -LiteralPath (Join-Path $profilePath 'Preferences') -PathType Leaf)
    )
}

function Get-ChromiumProfileDirectories {
    param([string]$UserDataDir)

    Assert-NotCDrivePath $UserDataDir 'Chromium user-data directory'

    $profiles = New-Object System.Collections.ArrayList
    $localState = Join-Path $UserDataDir 'Local State'

    if (Test-Path -LiteralPath $localState -PathType Leaf) {
        try {
            $state = Get-Content -LiteralPath $localState -Raw | ConvertFrom-Json
            if ($state.profile -and $state.profile.info_cache) {
                $state.profile.info_cache.PSObject.Properties |
                    ForEach-Object {
                        if (Test-ChromiumProfileDirectory $UserDataDir $_.Name) {
                            [void]$profiles.Add($_.Name)
                        }
                    }
            }
        } catch {
            Write-Warning "Could not parse Chromium Local State at ${localState}: $($_.Exception.Message)"
        }
    }

    foreach ($name in @('Default') + (Get-ChildItem -LiteralPath $UserDataDir -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'Profile *' } | Select-Object -ExpandProperty Name)) {
        if ((Test-ChromiumProfileDirectory $UserDataDir $name) -and $profiles -notcontains $name) {
            [void]$profiles.Add($name)
        }
    }

    return @($profiles)
}

function Start-ChromiumLinkedIn {
    param(
        [string]$Exe,
        [string]$UserDataDir,
        [string]$ProfileDirectory,
        [string]$Kind
    )

    Assert-NotCDrivePath $Exe 'Chromium executable'
    Assert-NotCDrivePath $UserDataDir 'Chromium user-data directory'

    $args = New-Object System.Collections.ArrayList
    [void]$args.Add("--user-data-dir=$UserDataDir")
    if (-not [string]::IsNullOrWhiteSpace($ProfileDirectory)) {
        [void]$args.Add("--profile-directory=$ProfileDirectory")
    }
    [void]$args.Add('--new-window')
    [void]$args.Add($LinkedInUrl)

    Write-Host ("[Chromium] exe='{0}' userData='{1}' profile='{2}' kind={3}" -f $Exe, $UserDataDir, $ProfileDirectory, $Kind)
    if (-not $DryRun) {
        Start-Process -FilePath $Exe -ArgumentList @($args)
    }
}

function Start-FirefoxLinkedIn {
    param(
        [string]$Exe,
        [string]$ProfileDir
    )

    Assert-NotCDrivePath $Exe 'Firefox executable'
    Assert-NotCDrivePath $ProfileDir 'Firefox profile directory'
    if (-not (Test-Path -LiteralPath $ProfileDir -PathType Container)) {
        return
    }

    Write-Host ("[Firefox] exe='{0}' profile='{1}'" -f $Exe, $ProfileDir)
    if (-not $DryRun) {
        Start-Process -FilePath $Exe -ArgumentList @('-new-instance', '-profile', $ProfileDir, $LinkedInUrl)
    }
}

Write-Host 'LinkedIn portable connector launcher'
Write-Host 'C-drive dependency policy: reject explicit C:\ paths and do not scan ProgramFiles, LOCALAPPDATA, APPDATA, or installed browser profiles.'
Write-Host 'Security policy: never copy, decrypt, export, import, or inject cookies, passwords, passkeys, or session tokens.'
Write-Host ''

Assert-NotCDrivePath $JobChromeUserDataDir 'JobChromeUserDataDir'
foreach ($dir in $ChromiumUserDataDirs) { Assert-NotCDrivePath $dir 'ChromiumUserDataDirs' }
foreach ($path in $ChromiumExecutablePaths) { Assert-NotCDrivePath $path 'ChromiumExecutablePaths' }
Assert-NotCDrivePath $FirefoxExecutablePath 'FirefoxExecutablePath'
foreach ($dir in $FirefoxProfileDirs) { Assert-NotCDrivePath $dir 'FirefoxProfileDirs' }

$chromiumExe = Resolve-Executable $ChromiumExecutablePaths
if (-not $chromiumExe) {
    Write-Warning 'No non-C Chromium executable was provided or resolvable. Use -ChromiumExecutablePaths with a portable browser path.'
} else {
    if (Test-Path -LiteralPath $JobChromeUserDataDir -PathType Container) {
        Start-ChromiumLinkedIn $chromiumExe $JobChromeUserDataDir '' 'job-dedicated'
    } else {
        Write-Warning "Job Chrome user-data directory not found: $JobChromeUserDataDir"
    }

    foreach ($userDataDir in $ChromiumUserDataDirs) {
        if (-not (Test-Path -LiteralPath $userDataDir -PathType Container)) {
            Write-Warning "Chromium user-data directory not found: $userDataDir"
            continue
        }
        foreach ($profileDirectory in Get-ChromiumProfileDirectories $userDataDir) {
            Start-ChromiumLinkedIn $chromiumExe $userDataDir $profileDirectory 'explicit-portable-profile'
        }
    }
}

if (-not [string]::IsNullOrWhiteSpace($FirefoxExecutablePath)) {
    foreach ($profileDir in $FirefoxProfileDirs) {
        Start-FirefoxLinkedIn $FirefoxExecutablePath $profileDir
    }
}
