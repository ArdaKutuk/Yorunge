$ErrorActionPreference = 'Stop'
Set-Location "$PSScriptRoot\.."
$fx = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
New-Item -ItemType Directory -Force Build | Out-Null
$png = [IO.File]::ReadAllBytes("$PWD\Docs\Icon.png")
[byte[]]$header = 0,0,1,0,1,0,0,0,0,0,1,0,32,0
[IO.File]::WriteAllBytes("$PWD\Build\Orbit.ico", $header + [BitConverter]::GetBytes($png.Length) + [BitConverter]::GetBytes([int]22) + $png)
& "$fx\csc.exe" /nologo /target:winexe /codepage:65001 /optimize+ /out:Build\Yorunge-Windows.exe /win32icon:Build\Orbit.ico /resource:Windows\Cities.txt,Cities /resource:Resources\Travel.png,Atlas /resource:Resources\Opening.mp4,Opening /lib:"$fx\WPF" /r:PresentationFramework.dll,PresentationCore.dll,WindowsBase.dll,System.Xaml.dll,System.Xml.dll Windows\Planner.cs Windows\Modules.cs
if ($LASTEXITCODE) { throw 'Compilation failed' }
$test = Start-Process Build\Yorunge-Windows.exe -ArgumentList '--test' -PassThru
if (!$test.WaitForExit(30000) -or $test.ExitCode -ne 0) { if (Test-Path Build\test-error.txt) { Get-Content Build\test-error.txt }; throw 'Planner test failed' }
