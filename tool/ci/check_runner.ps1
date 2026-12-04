# Checks that a self-hosted Windows runner has what the windows job needs,
# and says what is missing. Run by CI before the build.
$missing = @()
if (-not (Get-Command pwsh -ErrorAction SilentlyContinue)) {
  $missing += "- PowerShell 7 ('pwsh'): winget install Microsoft.PowerShell"
}
foreach ($c in 'git', 'bash') {
  if (-not (Get-Command $c -ErrorAction SilentlyContinue)) {
    $missing += "- the command '$c' (install Git for Windows, with Git Bash on PATH)"
  }
}
if (-not (Test-Path "$env:ProgramFiles\Git\bin\bash.exe")) {
  $missing += "- Git Bash at $env:ProgramFiles\Git\bin\bash.exe (install Git for Windows for all users)"
}
# flutter-action's script needs these (GitHub's image has them).
if (-not (Get-Command jq -ErrorAction SilentlyContinue)) {
  $missing += "- jq on PATH for the runner service (as Administrator: winget install jqlang.jq --scope machine; restart the runner)"
}
foreach ($t in 'curl', 'unzip', 'tar') {
  if (-not (Test-Path "$env:ProgramFiles\Git\usr\bin\$t.exe") -and -not (Get-Command $t -ErrorAction SilentlyContinue)) {
    $missing += "- the command '$t' (comes with Git for Windows)"
  }
}
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$vc = $null
if (Test-Path $vswhere) {
  $vc = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
}
if (-not $vc) {
  $missing += "- Visual Studio 2022 (or Build Tools) with 'Desktop development with C++'"
}
foreach ($dll in 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
  if (-not (Test-Path "$env:WINDIR\System32\$dll")) {
    $missing += "- $dll in System32 (install the Visual C++ Redistributable x64)"
  }
}
$iscc = "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe"
if (-not (Test-Path $iscc) -and -not (Get-Command choco -ErrorAction SilentlyContinue)) {
  $missing += "- Inno Setup 6 (or Chocolatey, so CI can install it)"
}
# Flutter needs symlinks for plugins: Developer Mode on, or an admin account.
$dev = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock' -Name AllowDevelopmentWithoutDevLicense -ErrorAction SilentlyContinue
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not ($dev -and $dev.AllowDevelopmentWithoutDevLicense -eq 1) -and -not $admin) {
  $missing += "- Developer Mode (Settings > System > For developers), so Flutter can make symlinks"
}
if ($missing.Count -gt 0) {
  $text = "The self-hosted Windows runner is missing:`n" + ($missing -join "`n")
  Write-Output "::error::$($text -replace "`n", '%0A')"
  Write-Output $text
  exit 1
}
Write-Output "Self-hosted Windows runner has: git, bash, jq, curl, unzip, tar, MSVC ($vc), VC++ runtime, Inno Setup or choco, symlinks"
