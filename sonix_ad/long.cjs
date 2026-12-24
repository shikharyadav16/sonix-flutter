const {createCanvas,loadImage,GlobalFonts}=require('@napi-rs/canvas'),fs=require('fs'),{spawn}=require('child_process')
for(const f of ['Wide','Heavy','Body'])GlobalFonts.registerFromPath(f+'.ttf',f)
const preview=process.argv[2]=='proof',W=preview?640:1920,H=W*9/16,c=createCanvas(W,H),g=c.getContext('2d'),P=Math.PI,T=P*2,beat=60/171,fps=30
const ink='#100d16',white='#fff6ec',red='#ff4236',pink='#ffabd9',violet='#936aff'
const palettes=require('./palettes.json')
let art=[],b,pulse
const sat=x=>Math.max(0,Math.min(1,x)),ease=x=>1-(1-sat(x))**4,smooth=x=>sat(x)**2*(3-2*sat(x)),pop=x=>1+2.5*(sat(x)-1)**3+1.5*(sat(x)-1)**2,lerp=(a,z,t)=>a+(z-a)*t
function at(x,y,s,r,fn){g.save();g.translate(x,y);g.rotate(r);g.scale(s,s);fn();g.restore()}
function rect(x,y,w,h,r,col){g.fillStyle=col;g.beginPath();g.roundRect(x,y,w,h,r);g.fill()}
function bg(col){g.fillStyle=col;g.fillRect(0,0,1920,1080)}
function grad(a,z){let l=g.createLinearGradient(100,0,1690,1080);l.addColorStop(0,a);l.addColorStop(1,z);return l}
function circle(x,y,r,col,stroke=0){g.beginPath();g.arc(x,y,r,0,T);if(stroke){g.strokeStyle=col;g.lineWidth=stroke;g.stroke()}else{g.fillStyle=col;g.fill()}}
function line(pts,w,col){g.beginPath();g.moveTo(...pts[0]);for(let p of pts.slice(1))g.lineTo(...p);g.strokeStyle=col;g.lineWidth=w;g.lineCap='round';g.lineJoin='round';g.stroke()}
function txt(str,x,y,size,col=white,font='Heavy',align='center',max=1850,stroke=false){
 g.font=size+'px '+font;g.textAlign=align;g.textBaseline='alphabetic'
 g.letterSpacing=(-size*(font=='Body'?.025:.054))+'px'
 if(stroke){g.strokeStyle=col;g.lineWidth=3;g.strokeText(str,x,y+size*.34,max)}
 else{g.fillStyle=col;g.fillText(str,x,y+size*.34,max)}
}
function note(x,y,h,col,r=0){at(x,y,h/162,r,()=>{
 g.translate(-159,-168)
 g.beginPath();g.ellipse(125,211,32,30,-.21,0,T);g.strokeStyle=col;g.lineWidth=14;g.stroke()
 line([[157,212],[157,94],[225,117],[225,156],[157,136]],14,col)
})}
function cover(i,x,y,w,r=0,rad=.055){
 at(x,y,w/500,r,()=>{g.beginPath();g.roundRect(-250,-250,500,500,500*rad);g.clip();g.drawImage(art[i],-250,-250,500,500);g.strokeStyle='#ffffff30';g.lineWidth=2;g.stroke()})
}
function star(x,y,r,col,rot=0){at(x,y,r,rot,()=>{for(let i=0;i<8;i++){g.rotate(P/4);g.fillStyle=col;g.fillRect(-.12,0,.24,1)}})}
function tri(x,y,s,col){g.beginPath();g.moveTo(x-s*.38,y-s*.6);g.lineTo(x+s*.58,y);g.lineTo(x-s*.38,y+s*.6);g.fillStyle=col;g.fill()}
function wave(x,y,w,h,color,n=48){for(let j=0;j<n;j++){let f=j/n,H=h*(.12+.88*Math.abs(Math.sin(f*13+b*1.4)*Math.cos(j*3.4-b*2)))*(.4+.6*Math.sin(P*f));rect(x+f*w,y-H/2,w/n*.65,H,w/n*.32,color)}}
function intro(){
 bg(ink)
 let a=smooth((b-2)/1.5),s=pop(b/1.5)
 for(let i=1;i<15;i++)circle(960,540,Math.max(0,(i*83+b*96)%1250), 'rgba(255,95,105,'+(.56*(1-a)*(1-i/15))+')',2.4)
 at(960,540,Math.max(.001,s)*(1+.05*pulse*(1-a)),.45*(1-ease(b/2)),()=>{
 let w=310+1000*a,h=310-122*a
 rect(-w/2,-h/2,w,h,h/2,grad(red,pink))
 at(-544*a,0,1,0,()=>{if(a<1)note(0,0,165*(1-a),ink);if(a>0){circle(-7,-7,30*a,ink,10*a);line([[16,16],[43,43]],10*a,ink)}})
 if(b>3.45){
 let q='Blinding Lights'.slice(0,Math.floor((b-3.45)*5.7));txt(q,-440,0,88,ink,'Body','left')
 let x=-426+g.measureText(q).width
 if(b<7)rect(x,-47,5,94,2,ink)
 let k=pop((b-6)/.7)*(1-.15*Math.sin(sat((b-7)/.6)*P))
 at(550,0,k,0,()=>{circle(0,0,70,ink);line([[-29,0],[28,0]],7,white);line([[3,-24],[28,0],[3,24]],7,white)})
 }
 })
 let z=smooth((b-7.35)/.65);if(z)circle(1510,540,1700*z,red)
}
function results(){
 bg(red)
 let u=b-8,k=smooth((u-5.7)/2.3)
 for(let i=-3;i<=3;i++){
 let a=ease((u-.17*(i+3))/1.6),y=540+i*217+820*(1-a)+Math.sign(i)*k*730
 let j=i+3,id=[3,9,8,0,1,2,4][j]
 at(960+(1-a)*-300, y,1,-.09*(1-a),()=>{
 if(!i)return
 rect(-650,-100,1300,200,38,'#cf302b')
 cover(id,-544,0,152)
 txt(['Levitating','Unholy','The Hills','','Espresso','Bad Habits','STAY'][j],-415,0,76,'#ffaba4','Heavy','left')
 wave(380,0,200,90,'#ff8277',25)
 })
 }
 let z=pop((u-.6)/1.5)
 at(960,540+720*(1-z),Math.max(.01,z)*(1-k*.5),0,()=>{
 rect(-700,-111,1400,222,44,ink)
 txt('Blinding Lights',-440,-29,84,white,'Heavy','left')
 txt('The Weeknd',-436,56,43,pink,'Body','left')
 circle(567,0,73,pink)
 if(u<4)tri(565,0,58,ink);else wave(521,0,95,92,ink,9)
 if(u>=4)circle(567,0,74+(u-4)*100,'rgba(255,255,255,'+(1-sat(u-4))+')',5)
 })
 if(k)circle(960,540,k*1150,ink)
 cover(0,960-540*(1-k),540+720*(1-z),Math.max(1,z*170+340*k),-.14*k)
}
function mosaic(){
 bg(ink)
 let u=b-16,a=ease(u/2),z=smooth((u-6.8)/1.2)
 let order=[1,2,5,12,20,7,18,10,3,9,15,4,11,8,13,14,21,22,6,19,25,30,17,0]
 for(let i=0;i<24;i++){
 let x=i%8,y=Math.floor(i/8),f=ease((u-.06*(i%7))/1.8),X=(x-3.5)*316+Math.sin(i*22)*54+35*Math.sin(u*.68+i),Y=(y-1)*413+Math.sin(i*2.4)*52+24*Math.cos(i+u*.88)
 if(y==1&&x>0&&x<7)continue
 let d=1+z*1.6
 cover(order[i],960+X*f*d,540+Y*f*d,Math.max(.01,(199+(i*47%126))*f*(1+.043*pulse)*d),.135*Math.cos(i+u*.6))
 }
 if(a<1)cover(0,960,540-690*a,510-255*a,-.14+a*.25)
 let v=u>4?u-4:u
 at(960,540,Math.max(.01,pop((v-.14)/1.2))*(1+z*1.4),0,()=>txt(u<4?'One song.':'A whole mood.',0,0,u<4?214:174,u<4?white:pink,'Wide','center',1450))
 if(z)rect(0,1080*(1-z),1920,1080,0,pink)
}
function kinetic(){
 let u=b-24
 bg(pink)
 for(let i=0;i<3;i++){
 let y=i*360,t=u-i*1.5,w=['TURN','IT','UP'][i],col=[ink,red,pink][i],fg=[pink,white,ink][i]
 if(t<0)continue
 at(0,y+180,1,0,()=>{
 g.beginPath();g.rect(0,-180,1920,360);g.clip()
 g.fillStyle=col;g.fillRect(0,-180,1920,360)
 let sign=i==1?-1:1
 let gap=[1310,540,860][i],x=960+sign*((1-ease(t/1.35))*1150-32*(u-5))
 for(let k=-4;k<=4;k++)if(Math.abs(x+k*gap-960)<1680)txt(w,x+k*gap,0,378,fg,'Wide','center',gap-55,k!=0)
 })
 }
 let f=smooth((u-6.7)/1.3)
 if(f){for(let i=0;i<7;i++)circle(960,540,Math.max(.1,f*(1150-i*150)),[ink,red,pink,ink,red,pink,ink][i])}
}
function vinyl(x,y,w,spin){
 at(x,y,w/710,spin,()=>{
 circle(0,0,355,'#0a090d')
 for(let i=0;i<4;i++){
 g.rotate(P/2)
 let l=g.createLinearGradient(0,0,335,0);l.addColorStop(0,'#45414c');l.addColorStop(1,'#0a090d')
 g.beginPath();g.moveTo(0,0);g.arc(0,0,351,-P/2,-.12);g.fillStyle=l;g.fill()
 }
 for(let r=140;r<350;r+=6)circle(0,0,r,'#ffffff24',1.2)
 circle(0,0,132,red);note(0,0,146,ink);circle(0,0,10,white)
 })
}
function player(){
 let u=b-32,a=ease(u/1.55),z=smooth((u-6.8)/1.2)
 bg(grad('#360d2e','#eb392f'))
 for(let i=0;i<10;i++)circle(545,540,400+i*72+25*Math.sin(u+i*.16),'#ffabce45',2)
 at(0,-1100*z,1,0,()=>{
 vinyl(510+154*a,540,660+14*pulse,u*.8)
 cover(0,510-104*a,540,666+14*pulse,-.14+.10*a)
 at(1170+880*(1-a),540,1,0,()=>{
 rect(-132,-386,810,772,58,ink)
 note(-43,-292,51,pink);txt('Sonix Music',3,-292,40,white,'Heavy','left')
 wave(404,-291,211,72,pink,23)
 txt('Blinding Lights',-62,-100,99,white,'Heavy','left',679)
 txt('The Weeknd',-58,-3,50,'#ceaebd','Body','left')
 rect(-56,105,661,7,4,'#51404f');let pos=661*(.0565+u*beat/200)
 rect(-56,105,pos,7,4,pink);circle(-56+pos,108,12,pink)
 txt('0:'+Math.floor(11.32+u*beat),-55,148,27,white,'Body','left');txt('3:20',605,148,27,white,'Body','right')
 circle(275,266,77+4*pulse,pink);for(let i of [-1,1]){rect(267+i*16,238,16,56,4,ink);at(275+i*195,266,1,i==1?0:P,()=>{tri(0,0,45,white);rect(24,-27,7,54,3,white)})}
 })
 })
 if(z)rect(0,1080*(1-z),1920,1080,0,white)
}
function playlists(){
 bg(white)
 let u=b-40,k=smooth((u-6.8)/1.2)
 for(let i=-3;i<=3;i++){
 let t=ease((u-Math.abs(i)*.28)/1.6)
 let x=i*(215+12*Math.sin(u*.7)),y=408+19*i*i
 cover([19,5,3,0,1,2,21][i+3],960+x*t+Math.sign(i)*k*1340,y-900*(1-t)-830*k,523+9*pulse,i*.135+.026*Math.sin(u+i))
 }
 let s=pop((u-2)/1.1)
 at(960,853+400*(1-s)+k*500,1,0,()=>{
 rect(-722,-123,1444,246,123,ink)
 txt('Make it yours.',-622,0,140,white,'Wide','left',1020)
 circle(588,0,96,red)
 if(u<4){line([[547,0],[629,0]],12,white);line([[588,-41],[588,41]],12,white)}
 else {at(588,0,pop((u-4)/.6),0,()=>line([[-41,0],[-12,31],[41,-31]],13,white));star(734,-145,68,red,u);star(-772,65,48,ink,-u)}
 })
}
function end(){
 let u=b-56,a=ease(u/2.15),z=ease((u-1.5)/1.35)
 bg(ink)
 for(let i=0;i<7;i++)circle(960,540,Math.max(.1,(1140-i*145)*(1-a)),[red,ink,pink,ink,red,ink,pink][i])
 let hue=grad(red,pink)
 note(960-527*z,540-37*z,217+125*(1-a),u<.62?ink:hue,-.55*(1-a))
 if(z>0){
 g.save();g.beginPath();g.rect(960-395*z,335,1000*z,344);g.clip();txt('Sonix Music',960+120+275*(1-z),500,199,white,'Heavy','center',1015);g.restore()
 }
 let q=ease((u-3.4)/1.15)
 if(q>0){g.globalAlpha=q;txt('Press play.',960,720+62*(1-q),61,pink,'Body');g.globalAlpha=1}
}
function wipe(u,col=ink){
 const p=smooth((u-14.45)/1.55)
 if(p)circle(960,540,1130*p,col)
}
function label(s,x,y,col=ink,fg=white){
 let w=g.measureText(s).width
 txt(s,x,y,56,col,'Body','center',1480)
}
function sound(){
 let u=b-40
 bg(white)
 let k=ease(u/2),a=smooth((u-3)/2),n=smooth((u-7)/2)
 for(let j=0;j<78;j++){
 let f=j/77, h=(.28+.72*Math.abs(Math.sin(j*1.32+u*.68)*Math.cos(j*.9-u*.86)))*450
 h*=.3+Math.sin(P*f)*.76
 for(let s of [-1,1])rect(23+j*24,540+s*560-h*k/2,16,h*k,8,j/77<.06+u/14?red:'#efd6cc')
 }
 at(960,540+500*(1-k),1,0,()=>{
 txt('Stream up to',0,-200,75,ink,'Body')
 let v=u<1.9?'48':u<3.1?'96':u<4.4?'160':'320'
 let w=1+.049*pulse
 at(0,28,w,0,()=>{
 txt(v,-230,0,350,ink,'Wide')
 txt('kbps',415,40,171,red,'Heavy')
 })
 let rates=['48','96','160','320']
 for(let j=0;j<4;j++){let x=(j-1.5)*213;rect(x-98,212,196,12,6,rates[j]==v?red:'#d7cfc6')}
 })
 if(u>9.5){
 let s=ease((u-9.5)/1.1)
 at(1540,338,s,-.19,()=>{circle(0,0,115,ink);txt('BEST',0,0,54,pink,'Wide')})
 }
 wipe(u,white)
}
function lists(){
 let u=b-56
 if(u<8){b=40+u;playlists();b=56+u;return}
 u-=8
 bg(white)
 let a=ease(u/1.4)
 at(0,0,1,0,()=>{
 txt('Create your',125,416,126,ink,'Heavy','left',807)
 txt('own playlists.',125,565,126,red,'Heavy','left',814)
 star(207,236,75,red,u*.4)
 })
 at(1370+865*(1-a),540,1,.05*(1-a),()=>{
 rect(-394,-424,788,848,61,ink)
 cover(0,-224,-256,223)
 txt('Night drive',-65,-290,71,white,'Heavy','left',420)
 txt('My playlist',-64,-201,41,pink,'Body','left')
 for(let i=0;i<3;i++){
 let z=pop((u-i*.88-.55)/1.15)
 at(0,-32+162*i+565*(1-z),Math.max(.001,z),0,()=>{
 rect(-342,-73,684,146,22,'#2c2530')
 cover([0,3,5][i],-262,0,118)
 txt(['Blinding Lights','Levitating','Faded'][i],-175,0,46,white,'Heavy','left',410)
 circle(280,0,37,pink);line([[264,-1],[276,11],[298,-13]],6,ink)
 })
 }
 })
 wipe(u+8)
}
function download(){
 let u=b-72,z=ease(u/1.75),p=smooth((u-1.35)/6),done=pop((u-7.1)/1.2)
 bg(ink)
 let x=471
 for(let i=0;i<7;i++)circle(x,540,351+i*57+u*3,'#ffb9d528',2)
 at(x,540,Math.max(.001,z),0,()=>{
 circle(0,0,326,'#29212d')
 g.beginPath();g.arc(0,0,326,-P/2,T*p-P/2);g.lineWidth=28;g.strokeStyle=pink;g.stroke()
 if(done<.5){
 let y=22*Math.sin(u*2)
 line([[0,-135+y],[0,61+y]],35,pink);line([[-93,-28+y],[0,63+y],[93,-28+y]],35,pink);line([[-124,137],[124,137]],33,pink)
 }else at(0,0,done,0,()=>{circle(0,0,310,pink);line([[-140,0],[-43,100],[138,-101]],40,ink)})
 })
 let v=ease((u-7.6)/1.35)
 g.save();g.beginPath();g.rect(940,260,960,585);g.clip()
 for(let i=0;i<2;i++){
 let y=540+600*(i-v)+500*(1-z)
 txt(i?'Listen':'Download',967,y-112,156,white,'Heavy','left',810)
 txt(i?'offline.':'your songs.',993,y+57,156,pink,'Heavy','left',810)
 if(!i)txt('Highest available quality',973,y+220,58,white,'Body','left',810)
 else wave(974,y+220,740,102,pink)
 }
 g.restore()
 wipe(u,pink)
}
function themeCard(j,x,y,w,rot,light=false){
 const [name,...colors]=palettes[j], [base,surface,fg]=colors.slice(light?4:0)
 at(x,y,w/430,rot,()=>{
 rect(-215,-339,430,678,42,base)
 txt(name,0,-272,42,fg,'Heavy')
 let round=[0,5,7,14,17].includes(j)
 if(round)circle(0,-37,181,fg,3)
 cover([0,1,3,5,19,2,21,13,25][j%9],0,-37,338,0,round?.5:.08)
 rect(-161,175,322,6,3,surface)
 rect(-161,175,135,6,3,fg)
 for(let s of [-1,1])at(118*s,253,1,s==1?0:P,()=>{tri(0,0,23,fg);rect(14,-14,4,28,1,fg)})
 circle(0,253,48,fg);tri(0,253,33,base)
 })
}
function themes(){
 let u=b-88
 bg(pink)
 let z=ease(u/1.6)
 txt('19 themes.',960,167-360*(1-z),167,ink,'Wide')
 let off= Math.min(4,Math.floor(u/3))+smooth((u%3-1.95)/1.05)*(u<12?1:0)
 for(let i=-3;i<8;i++){
 let d=i-off
 if(Math.abs(d)>3.3)continue
 let id=[16,13,8,0,1,2,4,7,18,5,12][i+3]
 themeCard(id,960+d*468,641+44*d*d+840*(1-z),428-Math.abs(d)*16,.06*d)
 }
 wipe(u,white)
}
function modes(){
 let u=b-104,z=smooth((u-3)/1.8)
 for(let i=0;i<2;i++){
 let dark=i===1
 g.save();g.beginPath();g.rect(i?1920*(1-z):0,0,i?1920*z:1920*(1-z),1080);g.clip()
 bg(dark?'#15131e':white)
 let col=dark?pink:ink
 txt(dark?'Dark mode.':'Light mode.',150,518,169,col,'Heavy','left',970)
 rect(157,692,226,115,60,col)
 circle(214+112*z,749,44,dark?ink:white)
 if(!dark)star(242,284,81,red,u*.3)
 else {circle(240,281,83,pink);circle(282,248,76,'#15131e')}
 themeCard(1,1443,540,536,.085*Math.sin(u*.7),!dark)
 g.restore()
 }
 if(u>=8){
 let v=u-8,a=ease(v/1.1)
 bg('#15131e')
 for(let j=1;j<44;j++){
 let x=(j*673)%1920,y=j*473%1080
 if(x>380&&x<1540&&y>202&&y<895)continue
 star(x,y,(7+8*Math.sin(j+v))*a,pink,v*.18+j)
 }
 at(960,540+800*(1-a),1,0,()=>{
 txt('Sleep timer',0,-228,135,white,'Wide')
 for(let i=0;i<3;i++){
 let x=340*(i-1),on=v>2&&i==1
 rect(x-155,-57,310,140,70,on?pink:'#36304a')
 txt(['15 min','30 min','1 hour'][i],x,13,56,on?ink:white,'Heavy')
 }
 wave(-478,234,956,149*(1-.92*smooth((v-2)/5)),pink)
 })
 }
 wipe(u,red)
}
function library(){
 let u=b-120,z=smooth((u-6.7)/1.4)
 bg(red)
 for(let i=-3;i<4;i++){
 let x=960+i*386-386*(u%3)/3
 let j=(i+9+Math.floor(u/3))%9
 cover(19+j,x,173-415*(1-ease(u/1.1)),361,.045*Math.sin(i+u*.33))
 cover(1+j,1920-x,907+415*(1-ease(u/1.1)),361,.045*Math.cos(i+u*.33))
 }
 rect(0,348,1920,384,0,red)
 txt('Hindi hits.',960-1960*z+1920*(1-ease(u/1.3)),540,228,ink,'Wide')
 txt('English hits.',960+1960*(1-z),540,219,white,'Wide')
 wipe(u)
}
function free(){
 let u=b-136
 bg(ink)
 let k=ease(u/2.3),z=smooth((u-6.8)/1.25)
 for(let i=-2;i<=2;i++){
 let x=960+Math.sign(i)*Math.sin(u*.46)*144
 txt('100%',x,540+i*360+1000*(1-k),422,i?red:white,'Wide','center',1710,i!=0)
 }
 if(z)circle(960,540,z*1150,red)
 if(u>7.65){
 let a=pop((u-7.65)/1.1)
 at(960,540,Math.max(a,.001),0,()=>{
 txt('100% Free.',0,-35,265,ink,'Wide','center',1650)
 let w=ease((u-9.4)/1.3)
 if(w)line([[-705,149],[-705+1410*w,137]],22,white)
 })
 star(1740,232,108*a,pink,u*.3);star(167,837,87*a,pink,-u*.3)
 }
 wipe(u)
}
function finale(){
 let u=b-152
 if(u>=8){b=56+u-8;end();return}
 bg(ink)
 let k=ease(u/2),z=smooth((u-5.6)/2.4)
 for(let i=0;i<18;i++){
 let angle=i*T/18+u*.17
 let x=Math.cos(angle)*909,y=Math.sin(angle)*540
 cover([0,1,3,7,8,11,9,18,16,19,25,28,2,6,5,12,13,15][i],960+x*k,540+y*k,Math.max(1,k*229),angle+.1)
 }
 at(960,540,Math.max(.01,pop(u/1.6)),0,()=>{
 txt('Your music.',0,-86,147,white,'Wide')
 if(u>2)txt('Your way.',0,94,147,pink,'Wide')
 })
 if(z)for(let i=0;i<7;i++)circle(960,540,(1140-i*145)*z,[red,ink,pink,ink,red,ink,pink][i])
}
function frame(x){
 b=x;pulse=Math.exp(-4*(x%2));g.save();g.scale(W/1920,W/1920);g.imageSmoothingQuality='medium'
 if(x<40)[intro,results,mosaic,kinetic,player][Math.floor(x/8)]()
 else [sound,lists,download,themes,modes,library,free,finale][Math.floor((x-40)/16)]()
 g.restore()
}
async function main(){
 art=await Promise.all(Array.from({length:31},(_,i)=>loadImage('c'+i+'.jpg')))
 if(preview){
 let sheet=createCanvas(1200,1575),ctx=sheet.getContext('2d')
 ;[36,42,52,61,66,70,77,84,91,96,101,106,110,116,123,131,141,149,155,158,166].forEach((x,i)=>{frame(x);ctx.drawImage(c,i%3*400,Math.floor(i/3)*225,400,225)})
 fs.writeFileSync('long-proof.jpg',sheet.toBuffer('image/jpeg',90));return
 }
 let ff=spawn('ffmpeg',['-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgba','-s','1920x1080','-r','30','-i','pipe:0','-an','-c:v','libx264','-threads','6','-preset','veryfast','-crf','15','-pix_fmt','yuv420p','long-visual.mp4'],{stdio:['pipe','inherit','inherit']})
 for(let i=0;i<Math.round(168*beat*fps);i++){
 frame(i/fps/beat)
 if(!ff.stdin.write(Buffer.from(c.data())))await new Promise(r=>ff.stdin.once('drain',r))
 if(i%90==0)console.log(i)
 }
 ff.stdin.end()
}
main()

