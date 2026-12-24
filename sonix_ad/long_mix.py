import numpy as np,subprocess
from scipy.signal import butter,sosfilt
from scipy.io.wavfile import write
rate=48000
beat=60/171
length=round(168*beat*30)/30
music=np.frombuffer(subprocess.check_output(['ffmpeg','-loglevel','error','-ss','0.078','-i','track.m4a','-t','60','-f','f32le','-ar',str(rate),'-ac','2','-']),dtype='<f4').reshape(-1,2)[:round(length*rate)]
t=np.arange(len(music))/rate
rng=np.random.default_rng(12)
def smooth(x):
 x=np.clip(x,0,1)
 return x*x*(3-2*x)
music=music*(.83-.27*smooth((t-10.2)/1.12))[:,None]
music *= (1-smooth((t-55.3)/2.25))[:,None]
effects=np.zeros_like(music)
def add(start,x,pan=0):
 i=int(start*rate)
 effects[i:i+len(x)] += x[:,None]*np.sqrt([1-pan,1+pan])
def tone(at,hz,vol,d=.13,pan=0):
 s=np.arange(int(d*rate))/rate
 add(at*beat,np.sin(2*np.pi*hz*(s+.012*(1-np.exp(-s*65))))*vol*np.exp(-6*s/d)*smooth(s/.003),pan)
for i in range(15):
 tone(3.45+(i+1)/5.7,640+rng.random()*160,.042,.045,i/23-.3)
for i in range(3):
 tone(65.1+.88*i,554.365*2**(i/6),.105,.18)
for b in [7.2,12,44.4,60,79.3,108,114]:
 tone(b,740,.12);tone(b+.21,1108.73,.077,.34)
for b in [2.7,8,16,24,25.5,27,32,40,56,64,72,88,91,94,97,100,104,112,120,127,136,144,152,160]:
 d=.45 if b%8==0 else .23
 s=np.arange(int(d*rate))/rate
 noise=sosfilt(butter(2,[420,6500],fs=rate,btype='bandpass',output='sos'),rng.normal(size=len(s)))
 add(b*beat-d*.72,noise*(np.sin(np.pi*s/d)**4)*.063,(-1)**int(b)*.42)
 tone(b,69,.12,.26)
for i,f in enumerate([370,554.365,739.989]):
 tone(162.6+.51*i,f,.095,.85)
env=smooth(t/.04)*(1-smooth((t-length+1.25)/1.23))
for name,x in [('mix',music+effects),('effects',effects)]:
 out=np.tanh(x*1.18)*env[:,None]*.97
 write('long-'+name+'.wav',rate,(out*32767).astype('<i2'))


