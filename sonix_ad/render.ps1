$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
node ad.cjs
if ($LASTEXITCODE) {throw 'Video render failed'}
python mix.py
if ($LASTEXITCODE) {throw 'Audio render failed'}
foreach($a in @('mix','effects')){
  $name = if ($a -eq 'mix') {'Sonix Music - Press Play.mp4'} else {'Sonix Music - FX Only.mp4'}
  ffmpeg -v error -y -i visual.mp4 -i "$a.wav" -c:v copy -c:a aac -b:a 256k -movflags +faststart "$name"
  if ($LASTEXITCODE) {throw 'Video export failed'}
}
