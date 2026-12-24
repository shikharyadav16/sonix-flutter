$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
node long.cjs
if ($LASTEXITCODE) {throw 'Video render failed'}
python long_mix.py
if ($LASTEXITCODE) {throw 'Audio render failed'}
foreach($a in @('mix','effects')){
  $name = if ($a -eq 'mix') {'Sonix Music 59s - Press Play.mp4'} else {'Sonix Music 59s - FX Only.mp4'}
  ffmpeg -v error -y -i long-visual.mp4 -i "long-$a.wav" -c:v copy -c:a aac -b:a 256k -movflags +faststart "$name"
  if ($LASTEXITCODE) {throw 'Video export failed'}
}

