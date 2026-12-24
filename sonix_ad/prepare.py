from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from PIL import Image
import numpy as np
for name,w,d in [('Wide',900,125),('Heavy',870,100),('Body',600,100)]:
 f=TTFont('./node_modules/@fontsource-variable/archivo/files/archivo-latin-standard-normal.woff2')
 f=instantiateVariableFont(f,{'wght':w,'wdth':d})
 f.flavor=None
 f.save(name+'.ttf')
out=Image.new('RGB',(800,400))
for i in range(31):
 a=Image.open('c%d.jpg'%i).convert('RGB')
 out.paste(a.resize((100,100)),(i%8*100,i//8*100))
out.save('covers.jpg')

