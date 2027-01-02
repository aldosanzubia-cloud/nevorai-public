extends "res://scripts/aurora_civic_humanoid.gd"
## Two original civilian palettes, scoped to harvest house residents only.
## All old roles and shared imported body resources remain unmodified.
var grower:=true
func _uniform_color(c:Color,p:Vector3)->Color:
 var coat:=p.y>.89 and c.r>.22 and c.r<.65 and c.r>c.g*1.12 and c.g>c.b*1.11
 var pants:=p.y<.95 and c.g>c.r*1.12 and c.g>c.b*1.07
 var tone:=clampf(maxf(c.r,maxf(c.g,c.b))/.52,.55,1.2)
 if coat:
  var fabric:=Color(.56,.34,.17) if grower else Color(.17,.31,.42)
  # Orchard work apron and educator's pale bib; actual garment vertices.
  if absf(p.x)<.16 and p.z<-.075 and p.y>1.00 and p.y<1.265:
   fabric=Color(.22,.38,.21) if grower else Color(.54,.56,.41)
  if p.y>1.285 and absf(p.x)>.20 and p.y<1.40:
   fabric=Color(.43,.48,.25) if grower else Color(.21,.42,.47)
  if p.y>1.18 and p.y<1.26 and p.x>.055 and p.x<.125 and p.z<-.075:
   fabric=Color(.84,.70,.36) if grower else Color(.75,.66,.45)
  return Color(fabric.r*tone,fabric.g*tone,fabric.b*tone,c.a)
 if pants:
  tone=clampf(maxf(c.r,maxf(c.g,c.b))/.287,.78,1.25)
  var base:=Color(.22,.28,.22) if grower else Color(.24,.22,.19)
  return Color(base.r*tone,base.g*tone,base.b*tone,c.a)
 return super._uniform_color(c,p)
func _face_color(c:Color,p:Vector3)->Color:
 var hair:=p.y>1.59 and c.r<.42 and c.g<.35 and c.b<.30 and c.r>c.g*1.07
 if hair:
  var tone:=clampf((c.r+c.g+c.b)/.57,.6,1.5)
  var h:=Color(.22,.11,.045) if grower else Color(.08,.07,.065)
  return Color(h.r*tone,h.g*tone,h.b*tone,c.a)
 if c.r>.60 and c.r>c.g*1.10 and c.g>c.b*1.07:
  var tint:=Color(.80,.71,.64) if grower else Color(.93,.85,.76)
  return Color(c.r*tint.r,c.g*tint.g,c.b*tint.b,c.a)
 return c
