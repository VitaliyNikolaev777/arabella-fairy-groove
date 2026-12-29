# Installs Arabella Fairy Groove on 64-bit Windows 10 or 11, for the person who runs it (no administrator rights).
#
#   powershell -ExecutionPolicy Bypass -File install.ps1              download Godot, build the game, install it, check that it starts
#   powershell -ExecutionPolicy Bypass -File install.ps1 -Ready       skip the building: download the finished game from the GitHub release
#   powershell -ExecutionPolicy Bypass -File install.ps1 -NoInstall   build only; the result stays in build\
#   powershell -ExecutionPolicy Bypass -File install.ps1 -Uninstall   remove the installed game (saved games are kept)
#   powershell -ExecutionPolicy Bypass -File install.ps1 -Clean       remove the downloaded tools and build files from this folder
#
# Nothing outside this folder is touched except the installed game itself:
#   %LOCALAPPDATA%\Programs\Arabella Fairy Groove   and one shortcut in the Start menu
# It can be run again at any time. The last line says DONE or FAILED.
param([switch]$Ready, [switch]$NoInstall, [switch]$Uninstall, [switch]$Clean)
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression.FileSystem

$Here = $PSScriptRoot
$Version = "4.7.2"
$Base = "https://github.com/godotengine/godot/releases/download/$Version-stable"
$ReadyBase = "https://github.com/VitaliyNikolaev777/arabella-fairy-groove/releases/latest/download"
$Tools = Join-Path $Here ".tools"
$Build = Join-Path $Here "build"
$Name = "Arabella Fairy Groove"
$Result = Join-Path $Build $Name
$Target = Join-Path $env:LOCALAPPDATA "Programs\$Name"
$Shortcut = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\$Name.lnk"
$GodotZip = "Godot_v$Version-stable_win64.exe.zip"
$GodotSha = "83decd58fdf67b9d657958a1ae6bf1929c20785315a81effe245874cdc57acb709bf868e00778a96984338c1b29dafdb453c6847747694621c6ecf5da2259993"
$Tpz = "Godot_v$Version-stable_export_templates.tpz"
$TpzSha = "ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079"
$Godot = Join-Path $Tools "Godot_v$Version-stable_win64_console.exe"

function Say($text) { Write-Host "==> $text" }
function Fail($text) { Write-Host "FAILED: $text"; exit 1 }
trap { Write-Host "FAILED: $_"; exit 1 }

function Remove-IfThere($path) { if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force } }

function Get-File($url, $file) {
	Say "downloading $(Split-Path $file -Leaf)"
	if (Get-Command curl.exe -ErrorAction SilentlyContinue) {
		& curl.exe -fL --retry 5 -sS -o $file $url
		if ($LASTEXITCODE -ne 0) { Fail "could not download $url" }
	} else { Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $file }
}
function Get-Checked($url, $file, $sha) {
	if ((Test-Path -LiteralPath $file) -and (Get-FileHash -Algorithm SHA512 -LiteralPath $file).Hash -eq $sha) { return }
	Get-File $url $file
	if ((Get-FileHash -Algorithm SHA512 -LiteralPath $file).Hash -ne $sha) { Remove-IfThere $file; Fail "$(Split-Path $file -Leaf) arrived damaged; run this again" }
}
function Assert-Room($gb) {
	$free = [math]::Floor((New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($Here))).AvailableFreeSpace / 1GB)
	if ($free -lt $gb) { Fail "about $gb GB of free disk space are needed here, $free GB are free" }
}
# Runs a program to its end, with everything it says in a log. Paths with spaces come already quoted.
function Invoke-Logged($program, $arguments, $log) {
	$p = Start-Process -FilePath $program -ArgumentList $arguments -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
	$null = $p.Handle
	$p.WaitForExit()
	return $p.ExitCode
}

if ($Uninstall) { Remove-IfThere $Target; Remove-IfThere $Shortcut; Write-Host "DONE: removed. Saved games are kept."; exit 0 }
if ($Clean) { Remove-IfThere $Tools; Remove-IfThere $Build; Remove-IfThere (Join-Path $Here ".godot"); Write-Host "DONE: tools and build files removed."; exit 0 }
if (-not [Environment]::Is64BitOperatingSystem) { Fail "a 64-bit Windows is needed" }

New-Item -ItemType Directory -Force $Tools, $Build | Out-Null
New-Item -ItemType File -Force (Join-Path $Build ".gdignore") | Out-Null
Remove-IfThere $Result
$Exe = Join-Path $Result "$Name.exe"

if ($Ready) {
	Assert-Room 3
	$zip = Join-Path $Tools "Arabella-Fairy-Groove-windows.zip"
	Get-File "$ReadyBase/Arabella-Fairy-Groove-windows.zip" $zip
	Get-File "$ReadyBase/SHA256SUMS.txt" (Join-Path $Tools "SHA256SUMS.txt")
	$sum = (Get-FileHash -Algorithm SHA256 -LiteralPath $zip).Hash.ToLower()
	if (-not (Select-String -LiteralPath (Join-Path $Tools "SHA256SUMS.txt") -SimpleMatch "$sum  Arabella-Fairy-Groove-windows.zip" -Quiet)) { Remove-IfThere $zip; Fail "the download arrived damaged; run this again" }
	[IO.Compression.ZipFile]::ExtractToDirectory($zip, $Build)
	Remove-IfThere $zip
} else {
	if (-not (Test-Path -LiteralPath (Join-Path $Here "project.godot"))) { Fail "project.godot is missing: run this from the game's own folder" }
	$Templates = Join-Path $Tools "editor_data\export_templates\$Version.stable"
	$Template = Join-Path $Templates "windows_release_x86_64.exe"
	if (Test-Path -LiteralPath $Template) { Assert-Room 3 } else { Assert-Room 6 }
	# 1. Godot. "._sc_" beside it keeps its settings in .tools, away from any Godot that is installed already.
	if (-not (Test-Path -LiteralPath $Godot)) {
		$zip = Join-Path $Tools $GodotZip
		Get-Checked "$Base/$GodotZip" $zip $GodotSha
		Expand-Archive -LiteralPath $zip -DestinationPath $Tools -Force
		Remove-IfThere $zip
	}
	New-Item -ItemType File -Force (Join-Path $Tools "._sc_") | Out-Null
	# 2. The export template: the empty player that the game is packed into. Godot offers all of them in one file; only one is kept.
	if (-not (Test-Path -LiteralPath $Template)) {
		$file = Join-Path $Tools $Tpz
		Get-Checked "$Base/$Tpz" $file $TpzSha
		New-Item -ItemType Directory -Force $Templates | Out-Null
		$z = [IO.Compression.ZipFile]::OpenRead($file)
		try {
			foreach ($n in "version.txt", "icudt_godot.dat", "windows_release_x86_64_console.exe", "windows_release_x86_64.exe") {
				$entry = $z.GetEntry("templates/$n")
				if ($entry) { [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $Templates $n), $true) }
			}
		} finally { $z.Dispose() }
		Remove-IfThere $file
	}
	# 3. Import the pictures and sounds, then pack the game.
	Say "importing pictures and sounds (a few minutes the first time)"
	$code = Invoke-Logged $Godot "--headless --path `"$Here`" --import" (Join-Path $Build "import.log")
	if ($code -ne 0) { Fail "the import stopped, see build\import.log" }
	Say "building the game"
	New-Item -ItemType Directory -Force $Result | Out-Null
	$code = Invoke-Logged $Godot "--headless --path `"$Here`" --export-release Windows `"$Exe`"" (Join-Path $Build "export.log")
	if ($code -ne 0) { Fail "the build stopped, see build\export.log" }
}
if (-not (Test-Path -LiteralPath $Exe)) { Fail "the game was not made, see the .log files in build\" }

# 4. Does it start? Without a window, for a few seconds, with a save folder of its own.
Say "checking that it starts"
$try = Join-Path ([IO.Path]::GetTempPath()) ("afg-" + [guid]::NewGuid())
New-Item -ItemType Directory $try | Out-Null
$env:AFG_USER = $try -replace "\\", "/"
$log = Join-Path $Build "start.log"
$code = Invoke-Logged $Exe "--headless --quit-after 300 --log-file `"$(Join-Path $Build 'game.log')`"" $log
Remove-Item Env:\AFG_USER
Remove-IfThere $try
if ($code -ne 0) { Fail "the game does not start (code $code), see build\start.log and build\game.log" }
$logs = @($log, "$log.err", (Join-Path $Build "game.log")) | Where-Object { Test-Path -LiteralPath $_ }
if (Select-String -LiteralPath $logs -Pattern "SCRIPT ERROR|Parse Error" -Quiet) { Fail "the game starts with errors, see build\game.log" }

if ($NoInstall) { Write-Host "DONE: the game is $Exe"; exit 0 }

# 5. Put it in its place.
New-Item -ItemType Directory -Force (Split-Path $Target) | Out-Null
Remove-IfThere $Target
Move-Item -LiteralPath $Result -Destination $Target
$link = (New-Object -ComObject WScript.Shell).CreateShortcut($Shortcut)
$link.TargetPath = Join-Path $Target "$Name.exe"
$link.WorkingDirectory = $Target
$link.Save()
Write-Host "DONE: installed. Start it from the Start menu, or with: & `"$(Join-Path $Target "$Name.exe")`""
