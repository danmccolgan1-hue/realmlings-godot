"""0.47.15: three high winds made from nothing but shaped noise (no recordings). python3 synth_storms.py <out folder>"""
import sys, os, subprocess
import numpy as np
from scipy.signal import stft, istft
SR=44100; OUT=sys.argv[1]; os.makedirs(OUT,exist_ok=True)
def walk(n,rate,seed,frames):   # a slow random line, about rate turns a second, 0..1
    r=np.random.default_rng(seed); k=int(n*rate)+4; x=np.linspace(0,k-1.001,frames); p=r.uniform(0,1,k); i=x.astype(int); f=x-i; f=f*f*(3-2*f); return p[i]*(1-f)+p[i+1]*f
def shaped(d,env,seed):   # white noise whose spectrum env(freqs, times) draws
    r=np.random.default_rng(seed); f,t,Z=stft(r.standard_normal(int(d*SR)),SR,nperseg=2048,noverlap=1536); g=env(np.maximum(f,20)[:,None],t[None,:]); _,y=istft(Z*g,SR,nperseg=2048,noverlap=1536); return y[:int(d*SR)]
def bell(f,c,w): return np.exp(-(np.log2(f/c)/w)**2)
def storm(d,seed,kind):
    out=[]
    for ch in (0,1):
        def env(f,t):
            n=t.shape[1]; s=seed*100; slow=walk(d,.35,s+1,n); gust=walk(d,1.1,s+2,n); flick=walk(d,6,s+3+ch,n); x=t[0]/d
            if kind=='gale':      # a steady roar with a hollow howl that climbs in every gust
                g=.35+.65*(.6*slow+.4*gust); body=np.minimum(1,(f/260)**-.95)*np.minimum(1,(f/110)**2)*g; how=0
                for k,(c,w,a) in enumerate([(330,.10,3.2),(520,.09,2.6),(860,.08,1.5)]): how=how+a*bell(f,c*2**(.55*(g-.6)+.12*walk(d,.8,s+10+k+7*ch,n)),w)*g**2.2
                return body*(.85+.3*flick)*.8+how*.8+.10*bell(f,3200,1.1)*g**2
            if kind=='shriek':    # sharp gusts whistling through gaps and rigging
                g=np.clip(walk(d,.75,s+4,n)*1.35-.2,.05,1)**1.5; g=g*.85+.12; body=np.minimum(1,(f/320)**-1.0)*np.minimum(1,(f/130)**2)*(.25+.6*g); w=0
                for k,(c,b,a) in enumerate([(780,.07,2.4),(1250,.06,2.0),(1900,.055,1.3),(2700,.06,.6)]): w=w+a*bell(f,c*2**(.6*(g-.5)+.18*walk(d,1.3,s+20+k+9*ch,n)),b)*np.clip(g-.05*k,0,1)**1.8
                return body*(.8+.4*flick)*.7+w*.75+.12*bell(f,4200,.9)*g**1.5
            rise=np.clip(x/.55,0,1)**1.7; g=(.08+.92*rise)*(.72+.28*gust)   # front: far away at first, then a wall of wind, spray and a deep shudder
            low=np.minimum(1.3,(f/170)**-1.0)*np.minimum(1,(f/60)**2)*g*(.8+.4*flick); how=2.0*bell(f,240*2**(.5*rise+.2*slow),.13)*g**1.6+1.3*bell(f,470*2**(.45*rise+.25*gust),.10)*g**2
            return low*.9+how*.75+.17*bell(f,5200,1.0)*rise**2.2*(.6+.4*gust)
        out.append(shaped(d,env,seed*10+ch))
    y=np.stack(out,1); m=y.mean(1,keepdims=True); y=.55*y+.45*m*1.3; f0=int((.5 if kind!='front' else .05)*SR); f1=int(2.6*SR); y[:f0]*=np.linspace(0,1,f0)[:,None]; y[-f1:]*=(np.linspace(1,0,f1)**1.6)[:,None]; return y
def save(y,name,lufs):
    y=y/np.abs(y).max()*.9; run=lambda z,p: subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ac','2','-ar',str(SR),'-i','-','-b:a','160k',p],input=z.astype(np.float32).tobytes(),check=True); tmp=OUT+'/tmp.mp3'; run(y,tmp)
    r=subprocess.run(['ffmpeg','-hide_banner','-i',tmp,'-af','ebur128','-f','null','-'],capture_output=True,text=True).stderr; i=float([l for l in r.splitlines() if ' I: ' in l][-1].split()[1]); y=np.tanh(y*10**((lufs-i)/20)/.95)*.95; run(y,f'{OUT}/{name}.mp3'); os.remove(tmp); print(name,'was',i,'LUFS, peak',round(float(np.abs(y).max()),2))
save(storm(13,1,'gale'),'storm_howl',-16)
save(storm(13,5,'shriek'),'storm_shriek',-16)
save(storm(14,3,'front'),'storm_front',-16)
