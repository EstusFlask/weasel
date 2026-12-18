Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$testWeaselHashes = @{
  Nightly = '9A4A2CD9464136A7900974E3AA6AABDB260FF4C821689FF7D69AD0CD658436A8'
  Patched = '4EFCBF07DACE5D0C4CF5DC72795507F9AD85A7952702E230F829D9C485F27908'
}

function Assert-Cs2VmIsolation([guid]$VmId) {
  $vm = Hyper-V\Get-VM -Id $VmId
  if ($null -eq $vm -or $vm.Id -ne $VmId -or $vm.State -ne 'Running') {
    throw 'The configured CS2 test VM must be running.'
  }
  if (@(Hyper-V\Get-VMNetworkAdapter -VM $vm).Count -ne 0) {
    throw 'The CS2 test VM must have zero virtual network adapters.'
  }
  if (@(Hyper-V\Get-VMAssignableDevice -VM $vm).Count -ne 0) {
    throw 'The CS2 test VM must have zero pass-through devices.'
  }
  if ((Hyper-V\Get-VMHost).EnableEnhancedSessionMode -ne $false) {
    throw 'The test host must have Hyper-V Enhanced Session Mode disabled.'
  }
}

function Get-Cs2CommandLineArguments([string]$CommandLine) {
  if ([string]::IsNullOrWhiteSpace($CommandLine)) {
    throw 'CS2 did not expose its command line.'
  }
  if (-not ('Weasel.Cs2Test.CommandLine' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;

namespace Weasel.Cs2Test {
  public static class CommandLine {
    [DllImport("shell32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern IntPtr CommandLineToArgvW(string commandLine, out int count);

    [DllImport("kernel32.dll")]
    private static extern IntPtr LocalFree(IntPtr memory);

    public static string[] Parse(string commandLine) {
      int count;
      IntPtr arguments = CommandLineToArgvW(commandLine, out count);
      if (arguments == IntPtr.Zero)
        throw new Win32Exception(Marshal.GetLastWin32Error());
      try {
        var result = new string[count];
        for (int i = 0; i < count; i++)
          result[i] = Marshal.PtrToStringUni(Marshal.ReadIntPtr(arguments, i * IntPtr.Size));
        return result;
      } finally {
        LocalFree(arguments);
      }
    }
  }
}
'@
  }
  [Weasel.Cs2Test.CommandLine]::Parse($CommandLine)
}

function Assert-Cs2GameProcess($Game, [int]$SessionId, [string]$GamePath) {
  if ($Game.Name -ine 'cs2.exe' -or $Game.SessionId -ne $SessionId -or
      $Game.ExecutablePath -ine $GamePath -or $Game.ProcessId -le 0 -or
      $null -eq $Game.CreationDate) {
    throw 'The new process is not CS2 in the expected guest session.'
  }
  $arguments = @(Get-Cs2CommandLineArguments $Game.CommandLine | Select-Object -Skip 1)
  if (@($arguments | Where-Object { $_ -ceq '-insecure' }).Count -ne 1 -or
      @($arguments | Where-Object { $_ -ceq '-steam' }).Count -gt 1 -or
      @($arguments | Where-Object { $_ -cnotin @('-insecure', '-steam') }).Count -ne 0) {
    throw 'The CS2 process must have exactly one -insecure argument and only approved arguments.'
  }
}

function Get-Cs2GuestGame($Guest) {
  Invoke-Command -Session $Guest -ScriptBlock {
    $ErrorActionPreference = 'Stop'
    $adapters = @(Get-NetAdapter -IncludeHidden |
      Where-Object { $_.HardwareInterface -or $_.Status -eq 'Up' })
    if ($adapters.Count -ne 0) {
      throw 'The guest reports a physical or active network adapter.'
    }
    Get-CimInstance Win32_Process -Filter "Name='cs2.exe' OR Name='csgo.exe'"
  }
}

function Get-Cs2GuestDesktop($Guest) {
  Invoke-Command -Session $Guest -ScriptBlock {
    $ErrorActionPreference = 'Stop'
    $screenUser = "$env:COMPUTERNAME\WeaselCs2"
    if ((Get-CimInstance Win32_ComputerSystem).UserName -ine $screenUser) {
      throw 'Sign into the local WeaselCs2 test account on the guest console.'
    }
    $sid = ([System.Security.Principal.NTAccount]$screenUser).Translate(
      [System.Security.Principal.SecurityIdentifier]).Value
    $shells = @(Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" |
      Where-Object { (Invoke-CimMethod -InputObject $_ -MethodName GetOwnerSid).Sid -eq $sid })
    if ($shells.Count -ne 1 -or $shells[0].SessionId -le 0) {
      throw 'The guest must have exactly one WeaselCs2 desktop session.'
    }
    $steamRoot = Join-Path ${env:ProgramFiles(x86)} 'Steam'
    $steamPath = Join-Path $steamRoot 'steam.exe'
    $gamePath = Join-Path $steamRoot 'steamapps\common\Counter-Strike Global Offensive\game\bin\win64\cs2.exe'
    if (-not (Test-Path -LiteralPath $steamPath -PathType Leaf) -or
        -not (Test-Path -LiteralPath $gamePath -PathType Leaf)) {
      throw 'Install Steam and CS2 in the default Steam library in the test guest.'
    }
    [pscustomobject]@{ User = $screenUser; Sid = $sid; SessionId = $shells[0].SessionId
      SteamPath = $steamPath; GamePath = $gamePath }
  }
}

function Assert-Cs2GuestWeasel($Guest, [string]$UserSid, [string]$ExpectedHash) {
  Invoke-Command -Session $Guest -ArgumentList $UserSid, $ExpectedHash -ScriptBlock {
    param($UserSid, $ExpectedHash)
    $ErrorActionPreference = 'Stop'
    if (-not [Environment]::Is64BitProcess) {
      throw 'The test requires a 64-bit guest PowerShell session.'
    }
    $classId = '{A3F4CDED-B1E9-41EE-9CA6-7B4D0DE6CB0A}'
    $userClasses = "Registry::HKEY_USERS\${UserSid}_Classes"
    if (-not (Test-Path -LiteralPath $userClasses)) {
      throw 'The test user COM registry hive is not loaded.'
    }
    if (Test-Path -LiteralPath "$userClasses\CLSID\$classId") {
      throw 'The test user has a per-user Weasel COM registration.'
    }
    $machineClass = "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Classes\CLSID\$classId\InprocServer32"
    $registeredDll = (Get-Item -LiteralPath $machineClass).GetValue('')
    $expectedDll = Join-Path $env:windir 'System32\weasel.dll'
    if ($registeredDll -ine $expectedDll -or
        (Get-FileHash -LiteralPath $expectedDll -Algorithm SHA256).Hash -ine $ExpectedHash) {
      throw 'The guest Weasel TSF registration does not match the selected build.'
    }
  }
}

function Test-Cs2GuestWeaselLoaded($Guest, [int]$GameId, [string]$ExpectedHash) {
  Invoke-Command -Session $Guest -ArgumentList $GameId, $ExpectedHash -ScriptBlock {
    param($GameId, $ExpectedHash)
    $ErrorActionPreference = 'Stop'
    try {
      $modules = @(Get-Process -Id $GameId -Module | Where-Object ModuleName -ieq 'weasel.dll')
    } catch {
      if (-not (Get-Process -Id $GameId -ErrorAction SilentlyContinue)) {
        return $false
      }
      throw
    }
    if ($modules.Count -eq 0) {
      return $false
    }
    $expectedDll = Join-Path $env:windir 'System32\weasel.dll'
    if ($modules.Count -ne 1 -or $modules[0].FileName -ine $expectedDll -or
        (Get-FileHash -LiteralPath $expectedDll -Algorithm SHA256).Hash -ine $ExpectedHash) {
      throw 'CS2 loaded a Weasel TSF module that does not match the selected build.'
    }
    return $true
  }
}

function Start-Cs2GuestTask($Guest, $Desktop, [string]$TaskName) {
  Invoke-Command -Session $Guest -ArgumentList $Desktop, $TaskName -ScriptBlock {
    param($Desktop, $TaskName)
    $ErrorActionPreference = 'Stop'
    $adapters = @(Get-NetAdapter -IncludeHidden |
      Where-Object { $_.HardwareInterface -or $_.Status -eq 'Up' })
    if ($adapters.Count -ne 0) {
      throw 'The guest reports a physical or active network adapter.'
    }
    if (@(Get-CimInstance Win32_Process -Filter "Name='cs2.exe' OR Name='csgo.exe' OR Name='steam.exe'").Count -ne 0) {
      throw 'Exit Steam and any Counter-Strike processes in the VM before running this test.'
    }
    $action = New-ScheduledTaskAction -Execute $Desktop.SteamPath `
      -Argument '-applaunch 730 -insecure' -WorkingDirectory (Split-Path $Desktop.SteamPath)
    $principal = New-ScheduledTaskPrincipal -UserId $Desktop.User -LogonType Interactive -RunLevel Limited
    Register-ScheduledTask -TaskName $TaskName -Action $action -Principal $principal | Out-Null
    Start-ScheduledTask -TaskName $TaskName
  }
}

function Stop-Cs2GuestTask($Guest, $Desktop, [string]$TaskName) {
  Invoke-Command -Session $Guest -ArgumentList $Desktop, $TaskName -ScriptBlock {
    param($Desktop, $TaskName)
    $ErrorActionPreference = 'Stop'
    $task = @(Get-ScheduledTask -TaskPath '\' | Where-Object TaskName -eq $TaskName)
    if ($task.Count -eq 0) {
      return
    }
    try {
      try {
        $task | Where-Object State -in 'Running', 'Queued' | Stop-ScheduledTask
      } finally {
        $task | Unregister-ScheduledTask -Confirm:$false
      }
    } finally {
      foreach ($name in @('steam.exe', 'cs2.exe')) {
        $processes = @(Get-CimInstance Win32_Process -Filter "Name='$name' AND SessionId=$($Desktop.SessionId)")
        foreach ($process in $processes) {
          $result = Invoke-CimMethod -InputObject $process -MethodName Terminate
          if ($result.ReturnValue -ne 0 -and
              (Get-CimInstance Win32_Process -Filter "ProcessId=$($process.ProcessId)")) {
            throw "Could not stop test guest process $($process.ProcessId)."
          }
        }
      }
    }
  }
}

function Invoke-WeaselCs2Offline {
  [CmdletBinding(PositionalBinding = $false)]
  param(
    [pscredential]$GuestCredential,
    [ValidateSet('Nightly', 'Patched')]
    [string]$WeaselBuild = 'Nightly'
  )

  if (-not (Get-Module -ListAvailable -Name Hyper-V)) {
    throw 'Hyper-V management tools are unavailable. CS2 was not started.'
  }
  Import-Module Hyper-V
  $vmId = [guid](Get-ItemPropertyValue -LiteralPath 'HKLM:\SOFTWARE\Rime\WeaselCs2Test' -Name VmId)
  if ($vmId -eq [guid]::Empty) {
    throw 'Configure the dedicated test VM ID in HKLM:\SOFTWARE\Rime\WeaselCs2Test.'
  }

  $mutex = [System.Threading.Mutex]::new($false, 'Global\WeaselCs2OfflineTest')
  $locked = $false
  $guest = $null
  $taskRequested = $false
  try {
    $locked = $mutex.WaitOne(0)
    if (-not $locked) {
      throw 'A CS2 offline test is already running.'
    }
    Assert-Cs2VmIsolation $vmId
    if ($null -eq $GuestCredential) {
      throw 'Pass a local guest administrator credential with -GuestCredential.'
    }
    $guest = New-PSSession -VMId $vmId -Credential $GuestCredential
    $desktop = Get-Cs2GuestDesktop $guest
    if (@(Get-Cs2GuestGame $guest).Count -ne 0) {
      throw 'A Counter-Strike process is already running in the test guest.'
    }
    $weaselHash = $testWeaselHashes[$WeaselBuild]
    Assert-Cs2GuestWeasel $guest $desktop.Sid $weaselHash
    Assert-Cs2VmIsolation $vmId
    $taskName = 'Weasel-CS2-Offline-' + [guid]::NewGuid().ToString('N')
    $taskRequested = $true
    Start-Cs2GuestTask $guest $desktop $taskName

    $game = $null
    $startup = [System.Diagnostics.Stopwatch]::StartNew()
    while ($startup.Elapsed.TotalSeconds -lt 120) {
      Assert-Cs2VmIsolation $vmId
      $processes = @(Get-Cs2GuestGame $guest)
      if ($processes.Count -gt 0) {
        if ($processes.Count -ne 1) {
          throw 'More than one Counter-Strike process appeared in the guest.'
        }
        $game = $processes[0]
        Assert-Cs2GameProcess $game $desktop.SessionId $desktop.GamePath
        break
      }
      Start-Sleep -Milliseconds 500
    }
    if ($null -eq $game) {
      throw 'No CS2 process appeared in the guest before the launch timed out.'
    }
    Assert-Cs2VmIsolation $vmId
    Write-Host 'CS2 verified in the isolated guest. Use local Practice and exit CS2 when done.'

    $weaselLoaded = $false
    while ($true) {
      Assert-Cs2VmIsolation $vmId
      $processes = @(Get-Cs2GuestGame $guest)
      if ($processes.Count -eq 0) {
        break
      }
      if ($processes.Count -ne 1 -or $processes[0].ProcessId -ne $game.ProcessId -or
          $processes[0].CreationDate -ne $game.CreationDate) {
        throw 'The verified CS2 process was replaced during the test.'
      }
      if (-not $weaselLoaded -and (Test-Cs2GuestWeaselLoaded $guest $game.ProcessId $weaselHash)) {
        $weaselLoaded = $true
        Write-Host "Confirmed $WeaselBuild Weasel TSF loaded in CS2. SHA-256 $weaselHash"
      }
      Start-Sleep -Seconds 2
    }
    if (-not $weaselLoaded) {
      throw 'CS2 exited before the selected Weasel TSF build was observed in the game.'
    }
  } finally {
    try {
      if ($taskRequested) {
        Stop-Cs2GuestTask $guest $desktop $taskName
      }
    } finally {
      try {
        if ($null -ne $guest) {
          Remove-PSSession $guest
        }
      } finally {
        if ($locked) {
          $mutex.ReleaseMutex()
        }
        $mutex.Dispose()
      }
    }
  }
}

Export-ModuleMember -Function Invoke-WeaselCs2Offline
