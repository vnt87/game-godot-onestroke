# Generates the game art with Codex CLI image generation.
# Usage: pwsh tools/gen_art.ps1 [-Only name1,name2]
# Each call uses the ChatGPT/Codex quota of the logged-in account.
param([string[]]$Only)

$ErrorActionPreference = 'Stop'
# pwsh -File passes "a,b" as one string; accept both forms.
if ($Only) { $Only = $Only | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ } }
$root = Split-Path -Parent $PSScriptRoot
$outDir = Join-Path $root 'assets/art/raw'
New-Item -ItemType Directory -Force $outDir | Out-Null

$style = 'Style: cozy pastel storybook mobile puzzle game art, soft cel shading, thick warm brown outlines, bright cheerful spring colors, high detail, no text, no watermark.'
$sprite = 'Isolated single object centered on a perfectly flat solid pure magenta (#FF00FF) background, no shadow on the background, no other objects, generous margin around the object.'

$assets = [ordered]@{
  bg_garden = @{ size = '1024x1536'; prompt = "Vertical portrait mobile game background of a cozy cottage garden seen from slightly above. Top: pink cherry blossom tree on the left, small stone fountain, wooden garden arch with roses and a little gate in the middle, corner of a cream cottage with a window and lantern on the right, watering can. Middle 60 percent of the image: a large EMPTY flat open green lawn with subtle clover patterns, framed by a border of cream paving stones, nothing placed on the lawn. Bottom: a few stepping stones, purple hydrangea bushes in both corners, a tree stump on the right. No characters, no animals, no UI, no puzzle lines. $style" }
  cat       = @{ size = '1024x1024'; prompt = "A cute chibi orange tabby kitten with white chest, eyes happily closed, mouth open smiling, wearing a straw sun hat with a pink ribbon and white flowers, red collar with a golden paw bell, one paw raised as if tapping, lying on its belly, three-quarter view. $sprite $style" }
  bird      = @{ size = '1024x1024'; prompt = "A cute small round blue songbird with white belly and orange beak, eyes happily closed, standing, side view facing left. $sprite $style" }
  node      = @{ size = '1024x1024'; prompt = "A round flat cream-colored stone disc seen straight from above, like a garden stepping stone token, with a single simple pink five-petal sakura flower with a yellow center painted in its middle, soft bevel edge and a subtle drop shadow beneath it. $sprite $style" }
  banner    = @{ size = '1536x1024'; prompt = "An empty horizontal rounded wooden signboard plaque for a mobile game level title, light cream wood face with a darker brown wooden rim, small brown paw print decorations near the left and right ends, the center is blank for text. $sprite $style" }
  star_on   = @{ size = '1024x1024'; prompt = "A single plump glossy golden yellow star icon with a soft highlight and brown outline, mobile game rating star. $sprite $style" }
  star_off  = @{ size = '1024x1024'; prompt = "A single plump dull brown empty star icon, an unearned rating star, carved wood look with brown outline. $sprite $style" }
  btn_round = @{ size = '1024x1024'; prompt = "A blank round wooden button for a mobile game, light brown wood face with darker brown rim and soft bevel, nothing on its face. $sprite $style" }
  btn_purple = @{ size = '1536x1024'; prompt = "A blank wide rounded pill-shaped glossy candy button for a mobile game, lavender purple with lighter top highlight and darker purple bottom edge, thick white inner border, nothing written on it. $sprite $style" }
  btn_yellow = @{ size = '1536x1024'; prompt = "A blank wide rounded pill-shaped glossy candy button for a mobile game, sunny golden yellow with lighter top highlight and darker orange bottom edge, thick white inner border, nothing written on it. $sprite $style" }
  star_bar  = @{ size = '1536x1024'; prompt = "An empty horizontal rounded wooden bar for holding three rating stars in a mobile game, dark brown polished wood with a lighter inner groove running along it, short and chunky, nothing on it. $sprite $style" }
  icon_gear    = @{ size = '1024x1024'; prompt = "A chunky settings gear icon, solid cream-white glyph with a thick dark brown outline, flat bold game UI icon. $sprite $style" }
  icon_pause   = @{ size = '1024x1024'; prompt = "A chunky pause icon made of two rounded vertical bars, solid cream-white glyph with a thick dark brown outline, flat bold game UI icon. $sprite $style" }
  icon_play    = @{ size = '1024x1024'; prompt = "A chunky play icon, a rounded right-pointing triangle, solid white glyph with a thick dark outline, flat bold game UI icon. $sprite $style" }
  icon_undo    = @{ size = '1024x1024'; prompt = "A chunky undo icon, a thick curved U-turn arrow pointing to the left, solid white glyph with a thick dark purple outline, flat bold game UI icon. $sprite $style" }
  icon_restart = @{ size = '1024x1024'; prompt = "A chunky restart icon, a thick circular clockwise arrow, solid white glyph with a thick dark blue outline, flat bold game UI icon. $sprite $style" }
  icon_bulb    = @{ size = '1024x1024'; prompt = "A chunky hint light bulb icon with short rays around it, solid white glyph with a thick dark orange-brown outline, flat bold game UI icon. $sprite $style" }
  btn_blue  = @{ size = '1536x1024'; prompt = "A blank wide rounded pill-shaped glossy candy button for a mobile game, sky blue with lighter top highlight and darker blue bottom edge, thick white inner border, nothing written on it. $sprite $style" }
}

foreach ($name in $assets.Keys) {
  if ($Only -and ($Only -notcontains $name)) { continue }
  $a = $assets[$name]
  $out = Join-Path $outDir "$name.png"
  $task = @"
Use your image generation tool to create exactly one image (size $($a.size)) from this prompt:

$($a.prompt)

Then save the generated image as a PNG file at this exact path: $out
Do not edit any other files. When done, reply with only the saved path.
"@
  Write-Host "=== Generating $name ==="
  $task | codex exec --skip-git-repo-check --ephemeral --sandbox workspace-write -C $root -
  if (Test-Path $out) { Write-Host "OK $out" } else { Write-Host "MISSING $out" }
}
