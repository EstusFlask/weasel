#Requires -Version 5.1
#Requires -PSEdition Desktop
[CmdletBinding(PositionalBinding = $false)]
param(
  [pscredential]$GuestCredential,
  [ValidateSet('Nightly', 'Patched')]
  [string]$WeaselBuild = 'Nightly'
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'WeaselCs2Offline.psm1') -Force
Invoke-WeaselCs2Offline -GuestCredential $GuestCredential -WeaselBuild $WeaselBuild
