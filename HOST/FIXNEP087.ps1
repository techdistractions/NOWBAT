param([Parameter(Mandatory=$true)][string]$Exe)
$ErrorActionPreference='Stop'
$path=(Resolve-Path -LiteralPath $Exe).Path
$b=[IO.File]::ReadAllBytes($path)
function U16([int]$p){[BitConverter]::ToUInt16($b,$p)}
if($b.Length -lt 64 -or (U16 0) -ne 0x5A4D){throw 'Not MZ'}
$h=[BitConverter]::ToInt32($b,60)
if($h -lt 64 -or $h+64 -gt $b.Length -or (U16 $h) -ne 0x454E){throw 'Not NE'}
$n=U16 ($h+28); $auto=U16 ($h+14); $code=U16 ($h+22); $t=$h+(U16 ($h+34))
if($n -ne 2 -or $code -ne 1 -or $auto -ne 2 -or $t+8*$n -gt $b.Length){throw 'Unexpected P086 NE layout'}
for($i=0;$i -lt $n;$i++){
 $p=$t+8*$i+4; $old=U16 $p
 if(($old -band 1) -ne $i){throw 'Unexpected segment type'}
 $new=$old -band 0xEFEF
 $b[$p]=[byte]($new -band 255); $b[$p+1]=[byte]($new -shr 8)
 Write-Output ('P087 segment {0}: {1:X4} -> {2:X4}' -f ($i+1),$old,$new)
}
[IO.File]::WriteAllBytes($path,$b)
