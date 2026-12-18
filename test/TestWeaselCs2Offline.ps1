$ErrorActionPreference = 'Stop'

if (Get-Module Hyper-V) {
  throw 'Run these tests in a fresh PowerShell process without Hyper-V loaded.'
}

$module = Import-Module (Join-Path $PSScriptRoot 'WeaselCs2Offline.psm1') -Force -PassThru
$global:WeaselCs2TestVm = @{
  Id = [guid]'1a2d0288-894c-4c2d-9aec-bca9fa74bc9b'
  State = 'Running'
  Adapters = @()
  Devices = @()
  Enhanced = $false
  QueryError = $false
}
$mockHyperV = New-Module -Name Hyper-V {
  function Get-VM([guid]$Id) {
    [pscustomobject]@{ Id = $global:WeaselCs2TestVm.Id; State = $global:WeaselCs2TestVm.State }
  }
  function Get-VMNetworkAdapter($VM) {
    if ($global:WeaselCs2TestVm.QueryError) { Write-Error 'adapter query failed' }
    $global:WeaselCs2TestVm.Adapters
  }
  function Get-VMAssignableDevice($VM) { $global:WeaselCs2TestVm.Devices }
  function Get-VMHost { [pscustomobject]@{ EnableEnhancedSessionMode = $global:WeaselCs2TestVm.Enhanced } }
}
Import-Module $mockHyperV -Global

try {
  & $module {
    function Assert-Rejected([scriptblock]$Action, [string]$Message) {
      try {
        & $Action
      } catch {
        if ($_.Exception.Message -notlike "*$Message*") { throw }
        return
      }
      throw "Expected refusal containing '$Message'."
    }

    $vm = $global:WeaselCs2TestVm
    Assert-Cs2VmIsolation $vm.Id
    Assert-Rejected { Assert-Cs2VmIsolation ([guid]::NewGuid()) } 'test VM must be running'
    $vm.State = 'Off'
    Assert-Rejected { Assert-Cs2VmIsolation $vm.Id } 'test VM must be running'
    $vm.State = 'Running'
    $vm.Adapters = @([pscustomobject]@{ SwitchName = $null })
    Assert-Rejected { Assert-Cs2VmIsolation $vm.Id } 'zero virtual network adapters'
    $vm.Adapters = @()
    $vm.QueryError = $true
    Assert-Rejected { Assert-Cs2VmIsolation $vm.Id } 'adapter query failed'
    $vm.QueryError = $false
    $vm.Devices = @('device')
    Assert-Rejected { Assert-Cs2VmIsolation $vm.Id } 'zero pass-through devices'
    $vm.Devices = @()
    $vm.Enhanced = $true
    Assert-Rejected { Assert-Cs2VmIsolation $vm.Id } 'Enhanced Session Mode disabled'
    $vm.Enhanced = $false

    $game = [pscustomobject]@{
      Name = 'cs2.exe'
      ExecutablePath = 'C:\Program Files (x86)\Steam\steamapps\common\Counter-Strike Global Offensive\game\bin\win64\cs2.exe'
      SessionId = 2
      ProcessId = 1722
      CreationDate = [datetime]::Now
      CommandLine = ''
    }
    $executable = '"' + $game.ExecutablePath + '"'
    $game.CommandLine = $executable + ' -steam "-insecure"'
    Assert-Cs2GameProcess $game 2 $game.ExecutablePath
    foreach ($arguments in @('', '-insecureXYZ', '-insecure -insecure', '-insecure -steam -steam',
        '-insecure +connect example.invalid', '"-insecure -steam"', '-secure -insecure', '"" -insecure')) {
      $game.CommandLine = "$executable $arguments"
      Assert-Rejected { Assert-Cs2GameProcess $game 2 $game.ExecutablePath } 'exactly one -insecure'
    }
    $game.CommandLine = ''
    Assert-Rejected { Assert-Cs2GameProcess $game 2 $game.ExecutablePath } 'did not expose its command line'
    $game.CommandLine = $executable + ' -insecure'
    Assert-Rejected { Assert-Cs2GameProcess $game 3 $game.ExecutablePath } 'expected guest session'
    Assert-Rejected { Assert-Cs2GameProcess $game 2 'C:\other\cs2.exe' } 'expected guest session'

    $desktop = [pscustomobject]@{ SessionId = 2; GamePath = $game.ExecutablePath; Sid = 'S-1-5-21-100-200-300-1001'
      SteamPath = 'C:\Program Files (x86)\Steam\steam.exe'; User = 'TESTVM\WeaselCs2' }
    $state = @{ Action = $null; Principal = $null; Starts = 0; AdapterError = $false
      Adapters = @(); Busy = $false }
    function Invoke-Command($Session, $ArgumentList, $ScriptBlock) { & $ScriptBlock @ArgumentList }
    function Get-NetAdapter([switch]$IncludeHidden) {
      if ($state.AdapterError) { Write-Error 'guest adapter query failed' }
      $state.Adapters
    }
    function Get-CimInstance($ClassName, $Filter) {
      if ($state.Busy) { [pscustomobject]@{ Name = 'steam.exe' } }
    }
    function New-ScheduledTaskAction($Execute, $Argument, $WorkingDirectory) {
      $state.Action = @{ Path = $Execute; Arguments = $Argument }
      $state.Action
    }
    function New-ScheduledTaskPrincipal($UserId, $LogonType, $RunLevel) {
      $state.Principal = @{ User = $UserId; Logon = $LogonType; Level = $RunLevel }
      $state.Principal
    }
    function Register-ScheduledTask($TaskName, $Action, $Principal) {}
    function Start-ScheduledTask($TaskName) { $state.Starts++ }

    $state.AdapterError = $true
    Assert-Rejected { Start-Cs2GuestTask 'dummy' $desktop 'dummy' } 'guest adapter query failed'
    $state.AdapterError = $false
    foreach ($adapter in @(@{ HardwareInterface = $true; Status = 'Disconnected' },
        @{ HardwareInterface = $false; Status = 'Up' })) {
      $state.Adapters = @([pscustomobject]$adapter)
      Assert-Rejected { Start-Cs2GuestTask 'dummy' $desktop 'dummy' } 'physical or active network adapter'
    }
    $state.Adapters = @()
    $state.Busy = $true
    Assert-Rejected { Start-Cs2GuestTask 'dummy' $desktop 'dummy' } 'Exit Steam'
    $state.Busy = $false
    if ($state.Starts -ne 0 -or $null -ne $state.Action) { throw 'A refused request created a launch action.' }
    Start-Cs2GuestTask 'dummy' $desktop 'dummy'
    if ($state.Starts -ne 1 -or $state.Action.Path -ne $desktop.SteamPath -or
        $state.Action.Arguments -cne '-applaunch 730 -insecure' -or
        $state.Principal.Logon -ne 'Interactive' -or $state.Principal.Level -ne 'Limited') {
      throw 'The guest did not schedule the fixed, non-elevated offline launch.'
    }

    $weaselDll = Join-Path $env:windir 'System32\weasel.dll'
    $state.RegistryDll = $weaselDll
    $state.RegistryHash = $testWeaselHashes.Nightly
    $state.PerUserRegistration = $false
    $state.LoadedModules = @()
    function Test-Path($LiteralPath) {
      if ($LiteralPath -like '*_Classes') { return $true }
      return $state.PerUserRegistration
    }
    function Get-Item($LiteralPath) {
      $registration = [pscustomobject]@{ Dll = $state.RegistryDll }
      Add-Member -InputObject $registration -MemberType ScriptMethod -Name GetValue -Value { param($Name) $this.Dll }
      $registration
    }
    function Get-FileHash($LiteralPath, $Algorithm) {
      if ($LiteralPath -ine $weaselDll -or $Algorithm -ne 'SHA256') { throw 'Unexpected DLL hash request.' }
      [pscustomobject]@{ Hash = $state.RegistryHash }
    }
    function Get-Process($Id, [switch]$Module) {
      if ($Module) { $state.LoadedModules }
    }
    Assert-Cs2GuestWeasel 'dummy' $desktop.Sid $testWeaselHashes.Nightly
    Assert-Rejected { Assert-Cs2GuestWeasel 'dummy' $desktop.Sid $testWeaselHashes.Patched } 'does not match'
    $state.PerUserRegistration = $true
    Assert-Rejected { Assert-Cs2GuestWeasel 'dummy' $desktop.Sid $testWeaselHashes.Nightly } 'per-user Weasel COM'
    $state.PerUserRegistration = $false
    $state.RegistryDll = 'C:\unexpected\weasel.dll'
    Assert-Rejected { Assert-Cs2GuestWeasel 'dummy' $desktop.Sid $testWeaselHashes.Nightly } 'does not match'
    $state.RegistryDll = $weaselDll
    if ((Test-Cs2GuestWeaselLoaded 'dummy' 1722 $testWeaselHashes.Nightly) -ne $false) {
      throw 'An unloaded Weasel module was reported as verified.'
    }
    $state.LoadedModules = @([pscustomobject]@{ ModuleName = 'weasel.dll'; FileName = $weaselDll })
    if (-not (Test-Cs2GuestWeaselLoaded 'dummy' 1722 $testWeaselHashes.Nightly)) {
      throw 'The selected Weasel DLL was not recognized.'
    }
    Assert-Rejected { Test-Cs2GuestWeaselLoaded 'dummy' 1722 $testWeaselHashes.Patched } 'does not match'
    $state.LoadedModules[0].FileName = 'C:\unexpected\weasel.dll'
    Assert-Rejected { Test-Cs2GuestWeaselLoaded 'dummy' 1722 $testWeaselHashes.Nightly } 'does not match'

    function Get-Module([switch]$ListAvailable, [string]$Name) { $mockHyperV }
    function Import-Module([string]$Name) {}
    function Get-ItemPropertyValue($LiteralPath, $Name) { $vm.Id.ToString() }
    function New-PSSession($VMId, $Credential) { $state.Connections++; 'dummy' }
    function Remove-PSSession($Session) { $state.Disconnects++ }
    function Get-Cs2GuestDesktop($Guest) { $desktop }
    function Get-Cs2GuestGame($Guest) {
      $state.Queries++
      if ($state.Queries -eq 1 -and $state.OldGame) { $state.Game }
      if ($state.Queries -in 2, 3) { $state.Game }
    }
    function Assert-Cs2GuestWeasel($Guest, $UserSid, $ExpectedHash) {
      if ($ExpectedHash -ne $state.GuestHash) { throw 'build mismatch before launch' }
    }
    function Test-Cs2GuestWeaselLoaded($Guest, $GameId, $ExpectedHash) {
      if ($GameId -ne $state.Game.ProcessId -or $ExpectedHash -ne $state.GuestHash) {
        throw 'Unexpected game or DLL hash in module check.'
      }
      return $state.ModulePresent
    }
    function Start-Cs2GuestTask($Guest, $Desktop, $TaskName) {
      $state.Starts++
      if ($state.AddAdapterAfterStart) { $vm.Adapters = @('new adapter') }
    }
    function Stop-Cs2GuestTask($Guest, $Desktop, $TaskName) { $state.Stops++ }
    function Start-Sleep($Seconds) {}
    function Write-Host($Object) {
      if ($Object -like 'CS2 verified *') { $state.Ready++ }
      if ($Object -like 'Confirmed *') { $state.BuildConfirmed++ }
    }

    $credential = [pscredential]::new('mock', [System.Security.SecureString]::new())
    $state = @{ Game = $game; OldGame = $false; Queries = 0; Starts = 0; Stops = 0
      Connections = 0; Disconnects = 0; AddAdapterAfterStart = $false; Ready = 0
      BuildConfirmed = 0; GuestHash = $testWeaselHashes.Nightly; ModulePresent = $true }
    $vm.Adapters = @('adapter')
    Assert-Rejected { Invoke-WeaselCs2Offline -GuestCredential $credential } 'zero virtual network adapters'
    if ($state.Connections -ne 0 -or $state.Starts -ne 0) { throw 'An attached adapter did not stop the host launch.' }
    $vm.Adapters = @()

    $state.OldGame = $true
    Assert-Rejected { Invoke-WeaselCs2Offline -GuestCredential $credential } 'already running'
    if ($state.Starts -ne 0 -or $state.Stops -ne 0) { throw 'A pre-existing game was touched.' }
    $state.OldGame = $false
    $state.Queries = 0
    Assert-Rejected { Invoke-WeaselCs2Offline -GuestCredential $credential -WeaselBuild Patched } 'build mismatch before launch'
    if ($state.Starts -ne 0 -or $state.Stops -ne 0) { throw 'A mismatched installation touched a launch task.' }
    $state.Queries = 0
    $game.CommandLine = $executable + ' -insecureXYZ'
    Assert-Rejected { Invoke-WeaselCs2Offline -GuestCredential $credential } 'exactly one -insecure'
    if ($state.Starts -ne 1 -or $state.Stops -ne 1) { throw 'An invalid game launch was not cleaned up.' }

    $state.Queries = 0
    $state.AddAdapterAfterStart = $true
    Assert-Rejected { Invoke-WeaselCs2Offline -GuestCredential $credential } 'zero virtual network adapters'
    if ($state.Starts -ne 2 -or $state.Stops -ne 2 -or $state.Ready -ne 0) {
      throw 'A guest that lost isolation was not stopped before being handed to the tester.'
    }
    $vm.Adapters = @()
    $state.AddAdapterAfterStart = $false

    $state.Queries = 0
    $game.CommandLine = $executable + ' -insecure'
    $state.GuestHash = $testWeaselHashes.Patched
    Invoke-WeaselCs2Offline -GuestCredential $credential -WeaselBuild Patched
    if ($state.Starts -ne 3 -or $state.Stops -ne 3 -or $state.Ready -ne 1 -or
        $state.BuildConfirmed -ne 1 -or $state.Connections -ne $state.Disconnects) {
      throw 'A verified game did not complete the launch and cleanup sequence.'
    }
    $state.Queries = 0
    $state.ModulePresent = $false
    Assert-Rejected { Invoke-WeaselCs2Offline -GuestCredential $credential -WeaselBuild Patched } 'exited before the selected Weasel TSF build'
    if ($state.Starts -ne 4 -or $state.Stops -ne 4 -or $state.BuildConfirmed -ne 1 -or
        $state.Connections -ne $state.Disconnects) {
      throw 'A game without an observed TSF module was not cleaned up.'
    }
  }
} finally {
  Remove-Module $mockHyperV, $module
  Remove-Variable WeaselCs2TestVm -Scope Global
}
Write-Output 'Offline CS2 guard tests passed. No real VM, Steam or CS2 process was started.'
