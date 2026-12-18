#Requires -Version 5.1

[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('Status', 'Enable', 'Restore')]
    [string] $Action = 'Status'
)

$ErrorActionPreference = 'Stop'
$profilePath = 'SOFTWARE\Microsoft\CTF\TIP\{A3F4CDED-B1E9-41EE-9CA6-7B4D0DE6CB0A}\LanguageProfile\0x00000804\{3D02CAB6-2B8E-4781-BA20-1C9267529467}'
$originalName = '小狼毫'
$testName = '拼音输入法'
$targetName = if ($Action -eq 'Enable') { $testName } else { $originalName }
$label = 'the installed Simplified Chinese Weasel profile'
$write = $Action -ne 'Status' -and $PSCmdlet.ShouldProcess($label, "Set its description to '$targetName'")

if ($write) {
    if (Get-Process -Name cs2,csgo -ErrorAction SilentlyContinue) {
        throw 'Exit Counter-Strike before changing the test profile description.'
    }
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    try {
        $principal = [Security.Principal.WindowsPrincipal]::new($identity)
        if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
            throw 'Run the Enable or Restore command in an elevated PowerShell window.'
        }
    } finally {
        $identity.Dispose()
    }
}

$profiles = @()
$changed = @()
try {
    foreach ($view in [Microsoft.Win32.RegistryView]::Registry64, [Microsoft.Win32.RegistryView]::Registry32) {
        $base = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, $view)
        try {
            $key = $base.OpenSubKey($profilePath, $write)
        } finally {
            $base.Dispose()
        }
        if ($null -eq $key) {
            throw "The Weasel profile is missing from $view."
        }
        $description = $key.GetValue('Description')
        $profiles += [pscustomobject]@{ View = $view; Key = $key; Description = $description }
        if ($description -cnotin @($originalName, $testName) -or
            $key.GetValueKind('Description') -ne [Microsoft.Win32.RegistryValueKind]::String) {
            throw "The Weasel profile description in $view differs from the two supported test names."
        }
    }

    if ($write) {
        foreach ($profile in $profiles) {
            if ($profile.Key.GetValue('Description') -cne $targetName) {
                $profile.Key.SetValue('Description', $targetName, [Microsoft.Win32.RegistryValueKind]::String)
                $changed += $profile
            }
        }
        foreach ($profile in $profiles) {
            if ($profile.Key.GetValue('Description') -cne $targetName) {
                throw "The test profile description did not update in $($profile.View)."
            }
        }
    }

    foreach ($profile in $profiles) {
        [pscustomobject]@{
            RegistryView = $profile.View
            Description = $profile.Key.GetValue('Description')
        }
    }
} catch {
    foreach ($profile in $changed) {
        try {
            $profile.Key.SetValue('Description', $profile.Description, [Microsoft.Win32.RegistryValueKind]::String)
        } catch {
            Write-Warning "Could not restore $($profile.View) after the error. Run the Restore command to retry."
        }
    }
    throw
} finally {
    foreach ($profile in $profiles) {
        $profile.Key.Dispose()
    }
}
