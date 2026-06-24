# LinkedIn Profile Connector Portable

PowerShell 5-compatible launcher for opening LinkedIn with explicit, non-`C:` browser executables and profile directories.

This tool intentionally has no default dependency on `C:\Program Files`, `%LOCALAPPDATA%`, `%APPDATA%`, installed browser profiles, cookies, passwords, passkeys, or session tokens. It rejects explicit `C:\` paths.

## Usage

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "F:\study\Windows\Applications\Web\LinkedIn\Automation\PowerShell\Tools\linkedin-profile-connector-portable\Connect-LinkedInPortable.ps1" `
  -ChromiumExecutablePaths "F:\path\to\portable\chrome.exe" `
  -ChromiumUserDataDirs "F:\path\to\portable\chrome-user-data" `
  -DryRun
```

Remove `-DryRun` after checking the targets.

## Important Limits

LinkedIn login still belongs to LinkedIn and the browser. This script does not bypass login, MFA, device checks, cookie protection, or browser account sync. If a profile is not already signed in through legitimate browser state, LinkedIn will ask you to sign in.

## Verification

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\Test-ConnectLinkedInPortable.ps1"
```
