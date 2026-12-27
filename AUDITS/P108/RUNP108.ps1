param([string]$Box='C:\Retro\Dosbox-X')
$ErrorActionPreference='Stop'
$root=Split-Path (Split-Path $PSScriptRoot)
$c=Join-Path $Box 'CDrive'
$tools=Join-Path $c 'TOOLS'
$ev=Join-Path $root ('_LOCAL\P108_'+[guid]::NewGuid().ToString('N'))
$out=Join-Path $root 'OUTPUT.ZIP'
New-Item -ItemType Directory -Path $ev -Force|Out-Null
function Select-Fixture([string]$requested,[string]$name) {
 $f=if($requested){$requested}else{Join-Path $tools $name}
 foreach($n in @('WIN.COM','NOTEPAD.EXE')){if(!(Test-Path (Join-Path $f $n))){throw "Missing $n in $f"}}
 return (Resolve-Path $f).Path
}
function Set-Conf([string]$s,[string]$key,[string]$value){
 $pattern='(?im)^\s*'+[regex]::Escape($key)+'\s*=.*$'
 if($s -notmatch $pattern){throw "Missing configuration key $key"}
 return [regex]::Replace($s,$pattern,[System.Text.RegularExpressions.MatchEvaluator]{param($m) "$key=$value"})
}
try {
 $real=Select-Fixture '' 'WIN3R'
 $prot=Select-Fixture '' 'WIN31'
 $nb3=Join-Path $root '_LOCAL\P108BUILD\NOWBAT3.EXE'
 if(!(Test-Path $nb3)){throw 'P108 build missing'}
 if((Get-FileHash $nb3).Hash -eq '3B56D2BBB46F8C9F52CF4A312346834951A444EE4BCBF8F336DE9187E7356FD4'){throw 'Stale P100 executable'}
 Copy-Item (Join-Path $root '_LOCAL\MAKE.LOG') $ev
 Copy-Item (Join-Path $root 'SRC\WAS.ASM') (Join-Path $ev 'WAS.ASM')
 Copy-Item (Join-Path $root 'SRC\WASUI.ASM') (Join-Path $ev 'WASUI.ASM')
 $exe=Join-Path $Box 'dosbox-x.exe'
 $base=Get-Content (Join-Path $Box 'dosbox-x.conf') -Raw
 $cases=@(@{Name='NOWBAT3_REAL';Fixture=$real;Mode='/R';CPU='8086_prefetch';Runner=$nb3},@{Name='NOWBAT3_STANDARD';Fixture=$prot;Mode='/S';CPU='386';Runner=$nb3},@{Name='NOWBAT3_ENHANCED';Fixture=$prot;Mode='/3';CPU='386';Runner=$nb3})
 foreach($case in $cases){
  $d=Join-Path $ev $case.Name; $g=Join-Path $d 'GUEST'; New-Item -ItemType Directory -Path $g -Force|Out-Null
  try {
   if(!(Test-Path $case.Runner)){throw ('Missing runner '+$case.Runner)}
   $script=Join-Path $PSScriptRoot 'CASE.WAS'
   Copy-Item $case.Runner (Join-Path $g 'NOWBAT.EXE')
   Copy-Item $script (Join-Path $g 'CASE.WAS')
   Copy-Item (Join-Path $case.Fixture 'NOTEPAD.EXE') $g
   if(Test-Path (Join-Path $case.Fixture 'SYSTEM.INI')){Copy-Item (Join-Path $case.Fixture 'SYSTEM.INI') (Join-Path $d 'SYSTEM.INI')}
   if(Test-Path (Join-Path $case.Fixture 'WIN.INI')){Copy-Item (Join-Path $case.Fixture 'WIN.INI') (Join-Path $d 'WIN.INI')}
   $hash=(Get-FileHash $script).Hash
   if((Get-FileHash (Join-Path $g 'CASE.WAS')).Hash -ne $hash){throw 'Staged script mismatch'}
   if((Get-FileHash (Join-Path $g 'NOWBAT.EXE')).Hash -ne (Get-FileHash $case.Runner).Hash){throw 'Staged executable mismatch'}
   $conf=Set-Conf $base 'machine' 'svga_s3'
   $conf=Set-Conf $conf 'cputype' $case.CPU
   $conf=Set-Conf $conf 'cycles' 'fixed 3000'
   $conf=Set-Conf $conf 'captures' $d
   $fixturePath=(Resolve-Path $case.Fixture).Path
   if(!$fixturePath.StartsWith($c+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Fixture must be inside DOSBox CDrive'}
   $dosPath=$fixturePath.Substring($c.Length)
   $boot="[autoexec]`r`nmount c `"$c`"`r`nmount d `"$g`"`r`nc:`r`nver set 3 30`r`ncd $dosPath`r`necho P108>D:\BOOT.OK`r`nDX-CAPTURE /V /-A WIN.COM $($case.Mode) D:\NOWBAT.EXE D:\CASE.WAS`r`necho RETURN>D:\DOSRET.OK`r`nexit`r`n"
   if($conf -notmatch '(?im)^\[autoexec\]'){throw 'Missing autoexec section'}
   $conf=[regex]::Replace($conf,'(?ims)^\[autoexec\].*\z',[System.Text.RegularExpressions.MatchEvaluator]{param($m) $boot})
   $run=Join-Path $d 'RUN.CONF'; Set-Content $run $conf -Encoding ASCII
   @('P108',('FIXTURE='+$fixturePath),('RUNNER='+$case.Runner),('RUNNER_SHA256='+(Get-FileHash $case.Runner).Hash),('SCRIPT_SHA256='+$hash),'WATCHDOG=30','CYCLES=3000')|Set-Content (Join-Path $d 'RUN.TXT')
   Write-Host "P108 $($case.Name) - $fixturePath"
   $proc=Start-Process $exe -ArgumentList ('-conf "'+$run+'"') -WorkingDirectory $Box -PassThru
   if(!$proc.WaitForExit(30000)){$proc.Kill();$proc.WaitForExit();'WATCHDOG'|Add-Content (Join-Path $d 'RUN.TXT')}else{'EXIT'|Add-Content (Join-Path $d 'RUN.TXT')}
   $log=Join-Path $g 'CASE.LOG'
   $complete=(Test-Path $log) -and ((Get-Content $log -Raw) -match 'P108_COMPLETE')
   @("SCRIPT_COMPLETE=$complete",('DOS_RETURN='+(Test-Path (Join-Path $g 'DOSRET.OK'))),('AVI_COUNT='+(@(Get-ChildItem $d -Filter '*.avi').Count)),'VISUAL_INPUT=REQUIRES_AVI_REVIEW')|Set-Content (Join-Path $d 'CHECKS.TXT')
  } catch { $_ | Out-String | Set-Content (Join-Path $d 'ERROR.TXT') }
 }
} catch { $_ | Out-String | Set-Content (Join-Path $ev 'ERROR.TXT'); Write-Host $_ }
finally {
 Compress-Archive -Path (Join-Path $ev '*') -DestinationPath $out -Force
 if(Test-Path $out){Remove-Item $ev -Recurse -Force}
 Write-Host "Return $out"
}
