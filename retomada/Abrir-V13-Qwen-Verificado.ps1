param([Parameter(Mandatory=$true)][string]$Godot,[switch]$Verify,[switch]$VerifyGraphics)
if($VerifyGraphics){$Verify=$true}
$ErrorActionPreference='Stop'
$base=(Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..\candidatas\minilife-v1.3')).Path
$u=$env:USERPROFILE
$ht=Join-Path $u 'AppData\Local\Temp'
$root=Join-Path $ht ('MiniMundos-FirstLife-P0-'+[guid]::NewGuid().ToString('N'))
$exe=Join-Path $u 'AppData\Local\Programs\Ollama\ollama.exe'
$runner=Join-Path (Split-Path $exe) 'lib\ollama\llama-server.exe'
$godot=(Resolve-Path -LiteralPath $Godot).Path
$models=Join-Path $u '.ollama\models'
$rel='manifests\registry.ollama.ai\library\qwen3\0.6b'
$sha='6F76D4346C34BA89DF6E137FB661B4BB4DAF322C1151B6EF0DFDA981070A851F'
function Port { @(netstat -ano | Where-Object {$_ -match '^\s*TCP\s+\S+:11435\s+\S+\s+LISTENING\s+\d+\s*$'}) }
function Run($file,$argv,$vars,$hidden) {
 $i=[Diagnostics.ProcessStartInfo]::new($file)
 $i.WorkingDirectory=$root;$i.UseShellExecute=$false;$i.CreateNoWindow=$hidden
 if($file -eq $exe){$i.RedirectStandardOutput=$true;$i.RedirectStandardError=$true}
 $i.Environment.Clear()
 foreach($k in @('SystemRoot','WINDIR','ComSpec','Path','PATHEXT','PROCESSOR_ARCHITECTURE','NUMBER_OF_PROCESSORS','ProgramFiles')){
  $v=[Environment]::GetEnvironmentVariable($k);if($v){$i.Environment[$k]=$v}
 }
 foreach($k in $vars.Keys){$i.Environment[$k]=[string]$vars[$k]}
 foreach($x in $argv){$i.ArgumentList.Add($x)}
 [Diagnostics.Process]::Start($i)
}
$proc=$null;$child=$null;$http=$null;$copiedBlobs=[Collections.Generic.List[string]]::new()
try {
 if((Get-FileHash -LiteralPath $exe).Hash -cne '38F6F442525D79D538E2902A2C879DE299CA055C7D586D59EB5F8C26473DE73E'){throw 'ollama_revisao_nao_verificada'}
 if((Get-FileHash -LiteralPath $runner).Hash -cne '3B4A96A42FCC48FA9F08BD3607660B509DC4B979FF5F644200A28289CDC7B385'){throw 'runner_revisao_nao_verificada'}
 if((Port).Count){throw 'porta_de_teste_ocupada'}
 $orig=Join-Path $models $rel
 if((Get-FileHash -LiteralPath $orig).Hash -cne $sha){throw 'modelo_nao_verificado'}
 New-Item -ItemType Directory -Path "$root\local","$root\roaming","$root\home","$root\temp","$root\models\blobs",(Split-Path "$root\models\$rel")|Out-Null
 Write-Output "Perfil isolado: $root"
 Copy-Item -LiteralPath $orig -Destination "$root\models\$rel"
 $m=Get-Content -LiteralPath "$root\models\$rel" -Raw|ConvertFrom-Json
 foreach($x in @($m.config)+@($m.layers)){
  if($x.digest -cnotmatch '^sha256:[0-9a-f]{64}$'){throw 'digest_invalido'}
  $n=$x.digest.Replace(':','-')
  $f=Get-Item -LiteralPath "$models\blobs\$n"
  if($f.Length -ne $x.size -or ($f.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'blob_invalido'}
  $copiedBlobs.Add("$root\models\blobs\$n")
 Copy-Item -LiteralPath $f.FullName -Destination "$root\models\blobs\$n"
  if((Get-FileHash -LiteralPath "$root\models\blobs\$n").Hash -ine $x.digest.Substring(7)){throw 'hash_blob_invalido'}
 }
 $sv=@{USERPROFILE="$root\home";HOME="$root\home";APPDATA="$root\roaming";LOCALAPPDATA="$root\local";TEMP="$root\temp";TMP="$root\temp";OLLAMA_HOST='127.0.0.1:11435';OLLAMA_NO_CLOUD='1';OLLAMA_MODELS="$root\models";OLLAMA_NOPRUNE='1';OLLAMA_LLM_LIBRARY='cpu';CUDA_VISIBLE_DEVICES='-1';HIP_VISIBLE_DEVICES='-1';ROCR_VISIBLE_DEVICES='-1';OLLAMA_VULKAN='false';OLLAMA_IGPU_ENABLE='false';NO_PROXY='127.0.0.1'}
 $proc=Run $exe @('serve') $sv $true
 $discard1=$proc.StandardOutput.ReadToEndAsync();$discard2=$proc.StandardError.ReadToEndAsync()
 $own="127\.0\.0\.1:11435\s+\S+\s+LISTENING\s+$($proc.Id)\s*$"
 $sw=[Diagnostics.Stopwatch]::StartNew()
 do{
  if($proc.HasExited){throw 'servidor_isolado_encerrado'}
  $lines=@(Port)
  if($lines.Count -and ($lines.Count -ne 1 -or $lines[0] -notmatch $own)){throw 'porta_nao_pertence_ao_teste'}
  if(!$lines.Count){Start-Sleep -Milliseconds 300}
 }until($lines.Count -or $sw.Elapsed.TotalSeconds -ge 16)
 if(!$lines.Count){throw 'ouvindo_loopback_nao_confirmado'}
 $h=[Net.Http.HttpClientHandler]::new();$h.UseProxy=$false;$h.AllowAutoRedirect=$false
 $http=[Net.Http.HttpClient]::new($h);$http.Timeout=[TimeSpan]::FromSeconds(3)
 $status=$http.GetStringAsync('http://127.0.0.1:11435/api/status').GetAwaiter().GetResult()|ConvertFrom-Json
 if($status.cloud.disabled -ne $true){throw 'nuvem_nao_confirmada_desligada'}
 $catalog=$http.GetStringAsync('http://127.0.0.1:11435/api/tags').GetAwaiter().GetResult()|ConvertFrom-Json
 if(@($catalog.models).Count -ne 1 -or $catalog.models[0].name -ne 'qwen3:0.6b' -or $catalog.models[0].digest -notin @($sha,'7df6b6e09427a769808717c0a93cadc4ae99ed4eb8bf5ca557c90846becea435')){throw 'catalogo_divergente'}
 $v=@{USERPROFILE=$u;APPDATA="$root\roaming";LOCALAPPDATA="$root\local";TEMP=$ht;TMP=$ht;MINIMUNDOS_FIRST_LIFE_TEST_ROOT=$root;MM_V11_LOG='1';MM_V11_OLLAMA='verified-loopback';NO_PROXY='127.0.0.1'}
 $args2=@('--path',"$base\game",'--log-file',"$root\godot.log",'--max-fps','60')
 if($Verify){
  if($VerifyGraphics){$args2+=@('--position','-985,-650','--resolution','960x540')}else{$args2+='--headless'}
  $args2+=@('--script','res://prototype/minilife_ai/hybrid/diary/verify_v11.gd','--','--real')
 }
 else{$args2+=@('--script','res://prototype/minilife_ai/hybrid/diary/play.gd')}
 $child=Run $godot $args2 $v ([bool]$Verify)
 if($Verify -and !$child.WaitForExit(38000)){throw 'teste_excedeu_prazo'}
 $child.WaitForExit()
 if($child.ExitCode){throw "godot_exit_$($child.ExitCode)"}
 'MODELO_LOCAL_SESSAO_OK'
} catch {
 if(Test-Path -LiteralPath $root){Set-Content -LiteralPath "$root\status.txt" -Value $_.Exception.Message}
 throw
} finally {
 if($child -and !$child.HasExited){$child.Kill($true);[void]$child.WaitForExit(3000)}
 if($proc -and !$proc.HasExited){$proc.Kill($true);[void]$proc.WaitForExit(3000)}
 if($http){$http.Dispose()}
 if(!$proc -or $proc.HasExited){foreach($f in $copiedBlobs){if(Test-Path -LiteralPath $f -PathType Leaf){Remove-Item -LiteralPath $f -ErrorAction SilentlyContinue}}}
}



