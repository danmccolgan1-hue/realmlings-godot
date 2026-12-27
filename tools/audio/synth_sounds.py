"""0.47.4: sounds made from nothing but arithmetic (no recordings, no sample libraries): a galloping horse, a war horn
and five victory pieces. python3 synth.py <out folder>   (numpy, scipy, ffmpeg)"""
import sys, os, subprocess, zlib
import numpy as np
from scipy.signal import fftconvolve, butter, sosfilt, lfilter
SR=44100; OUT=sys.argv[1]; os.makedirs(OUT,exist_ok=True); rng=np.random.default_rng(11)
def bp(x,lo,hi,o=2): return sosfilt(butter(o,[lo,hi],'band',fs=SR,output='sos'),x,axis=0)
def lp(x,f,o=2): return sosfilt(butter(o,f,fs=SR,output='sos'),x,axis=0)
def T(d): return np.arange(int(d*SR))/SR
def save(y,name,lufs,fade=.05,ch=None):
    y=np.atleast_2d(y.T).T; f=int(fade*SR); y=y.copy(); y[-f:]*=np.linspace(1,0,f)[:,None]; y=y/np.abs(y).max()*.9
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ac',str(y.shape[1]),'-ar',str(SR),'-i','-','-b:a','160k',OUT+'/tmp.mp3'],input=y.astype(np.float32).tobytes(),check=True)
    r=subprocess.run(['ffmpeg','-hide_banner','-i',OUT+'/tmp.mp3','-af','ebur128','-f','null','-'],capture_output=True,text=True).stderr
    i=float([l for l in r.splitlines() if ' I: ' in l][-1].split()[1]); g=min(10**((lufs-i)/20),1/.9*.97)
    if 10**((lufs-i)/20)>g: y=np.tanh(y*10**((lufs-i)/20)/.95)*.95
    else: y=y*g
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ac',str(y.shape[1]),'-ar',str(SR),'-i','-','-b:a','160k',f'{OUT}/{name}.mp3'],input=y.astype(np.float32).tobytes(),check=True); os.remove(OUT+'/tmp.mp3')
def modes(fs,gs,ds,d):
    t=T(d); return sum(g*np.sin(2*np.pi*f*t+rng.uniform(0,.6))*np.exp(-t/dd) for f,g,dd in zip(fs,gs,ds))
# ---------------------------------------------------------------- the horse: hooves on packed earth
def hoof(g,pitch):
    d=.22; t=T(d); p=pitch*rng.uniform(.95,1.05)
    thud=np.sin(2*np.pi*(95*p*t+22*p*.02*(1-np.exp(-t/.02))))*np.exp(-t/.03)*.13
    body=modes([330*p,455*p,590*p,870*p,1310*p],[1,.8,.42,.3,.14],[.017,.014,.011,.008,.006],d)*.42
    knock=bp(rng.standard_normal(len(t)),300,2300)*np.exp(-t/.013)*.95
    grit=bp(rng.standard_normal(len(t)),1200,5200)*np.where(t<.012,t/.012,np.exp(-(t-.012)/.032))*.2
    a=np.minimum(t/.0012,1); return (thud+body+knock+grit)*a*g
def gallop(start,period,pitch,seed,d=1.6):
    global rng; rng=np.random.default_rng(seed); y=np.zeros(int((d+.4)*SR)); t0=start-period
    while t0<d:
        for off,g,p in [(0,.95,1.0),(.205,.62,1.1),(.375,.42,.9),(.44,.3,1.16)]:
            t=t0+off*period+rng.uniform(-.006,.006)
            if 0<=t<d: h=hoof(g*rng.uniform(.88,1.1),p*pitch); i=int(t*SR); e=min(len(y),i+len(h)); y[i:e]+=h[:e-i]
        t=t0+rng.uniform(.1,.16)   # the harness
        if t>0:
            k=T(.12); j=modes([3900*rng.uniform(.95,1.05),5300,6700],[1,.7,.5],[.02,.016,.012],.12)*.028; i=int(t*SR); y[i:i+len(j)]+=j
        t0+=period
    y=y[:int(d*SR)]; r=np.random.default_rng(3).standard_normal(int(.18*SR))*np.exp(-T(.18)/.035); y=y+.10*fftconvolve(y,bp(r,150,2500)/8)[:len(y)]
    y[:int(.004*SR)]*=np.linspace(0,1,int(.004*SR)); return y
save(gallop(.05,.475,1.0,1),'mv_cavalry',-23.5,.22)
for n,(s,p,q) in enumerate([(.04,.47,1.0),(.10,.455,.95),(.03,.49,1.05),(.07,.46,.98)]): save(gallop(s,p,q,20+n),f'rider_mv_{n+1}',-24.8,.22)
# ---------------------------------------------------------------- wind: a buzzing lip through a growing brightness
def wind(f,d,g=1,bright=6.,att=.06,rel=.12,vib=0.,breath=.02,scoop=0.,maxh=30,seed=0,bend=0.):
    r=np.random.default_rng(seed); t=T(d+rel); n=len(t)
    env=np.minimum(t/att,1)**1.2*np.where(t<d,1,np.maximum(0,1-(t-d)/rel)**1.5); env*=1-.16*np.exp(-((t-att*2.2)/.09)**2)
    drift=lp(r.standard_normal(n),6)*.0028/ .017*.35
    fr=f*(1-scoop*np.exp(-t/.045)+bend*np.minimum(1,np.maximum(0,(t-d*.8)/(d*.2+rel)))+vib*np.sin(2*np.pi*5.2*t)*np.clip((t-.35)/.4,0,1)+np.clip(drift,-.004,.004))
    ph=2*np.pi*np.cumsum(fr)/SR; y=np.zeros(n)
    for h in range(1,maxh+1):
        if f*h>14000: break
        cut=1+bright*env**1.6; y+=np.sin(h*ph+r.uniform(0,6.28))*(1/(1+(h/cut)**2.6))/h**.35
    y=y/np.sqrt(cut if False else 1+bright)*env; y+=bp(r.standard_normal(n),f*1.5,min(f*9,12000))*breath*env
    return y*g
def peak(y,f,q,g): 
    from scipy.signal import iirpeak
    b,a=iirpeak(f,q,fs=SR); return y+g*lfilter(b,a,y)
def space(y,rt,wet,lo=150,hi=4200,seed=5):
    r=np.random.default_rng(seed); L=int(rt*SR); ir=r.standard_normal((L,2))*np.exp(-np.arange(L)/SR*6.9/rt)[:,None]; ir=bp(ir,lo,hi); ir/=np.sqrt((ir**2).sum(0)); y=np.atleast_2d(y.T).T
    y=y if y.shape[1]==2 else np.repeat(y,2,1); return y+wet*np.stack([fftconvolve(y[:,c],ir[:,c])[:len(y)] for c in(0,1)],1)
# the war horn: a great horn with a rough edge
y=np.zeros(int(4*SR))
for t0,d,f,g in [(.05,3.8,82.4,.85)]:   # (0.47.5, Daniel: the first call's tone alone, held; the clip ends at 4 s)
    for k,(m,gg) in enumerate([(1,1),(1.004,.6),(.5,.45),(1.5,.12)]):
        w=wind(f*m,d,g*gg,5.5,.13,.5,.003,.05,.10,26,40+k,-.03); w*=1+.16*np.sin(2*np.pi*27*np.arange(len(w))/SR); i=int(t0*SR); w=w[:len(y)-i]; y[i:i+len(w)]+=w
y=peak(peak(lp(y,1500),330,2.5,1.0),620,3,.5); y=np.tanh(y/np.abs(y).max()*1.6); save(space(y,3.0,.5).mean(1),'war horn',-16.5,.25)
# ---------------------------------------------------------------- the victory pieces' players
N=['C','Db','D','Eb','E','F','Gb','G','Ab','A','Bb','B']
def midi(s): return N.index(s[:-1].replace('F#','Gb').replace('C#','Db').replace('G#','Ab'))+12*(int(s[-1])+1)
def pluck(f,d,bright,decay,seed):   # Karplus and Strong's string
    r=np.random.default_rng(seed); n=int(d*SR); P=SR/f; L=int(P-.5); frac=P-.5-L; ex=lp(r.uniform(-1,1,L),bright); ex-=ex.mean(); x=np.zeros(n); x[:L]=ex; g=decay**(1/f)
    a=np.zeros(L+3); a[0]=1; c=(1-frac)/(1+frac) if frac>.0 else 0.
    a[L]=-g*.5*(1-frac); a[L+1]=-g*.5; a[L+2]=-g*.5*frac
    return lfilter([1.],a,x)
cache={}
def note(i,m,dur):
    f=440*2**((m-69)/12); sd=zlib.crc32(f'{i}{m}'.encode()); d=dur
    if i=='trumpet': return peak(peak(wind(f,d,1,9,.028,.12,.004,.012,.03,28,sd),1200,1.4,.8),2600,2,.4)
    if i in('french_horn',): return peak(lp(wind(f,d,1,3.6,.06,.2,.002,.014,.02,18,sd),2600),480,1.5,.6)
    if i in('trombone','brass_section'): return peak(wind(f,d,1,7.5,.04,.14,.002,.012,.03,26,sd),700,1.4,.6)
    if i=='tuba': return lp(wind(f,d,1,4,.05,.18,0,.01,.02,20,sd),1100)
    if i=='recorder': return wind(f,d,1,1.0,.035,.09,.005,.07,.01,6,sd)
    if i=='orchestral_harp': return pluck(f,2.8,3200,.12**.9,sd)
    if i=='acoustic_guitar_nylon': return peak(pluck(f,1.8,2400,.02,sd),210,1.5,.5)
    if i=='dulcimer': return pluck(f,2.2,7000,.05,sd)+.7*pluck(f*1.003,2.2,7000,.05,sd+1)
    if i=='timpani':
        t=T(1.8); return modes([f,f*1.5,f*1.99,f*2.44,f*2.9],[1,.75,.45,.25,.15],[.6,.45,.32,.22,.15],1.8)*np.minimum(t/.002,1)+lp(np.random.default_rng(sd).standard_normal(len(t)),700)*np.exp(-t/.02)*1.6
    if i in('taiko_drum','melodic_tom'):
        big=i[0]=='t'; f0=(62 if big else 105)*2**((m-50)/24); t=T(1.0); return np.sin(2*np.pi*(f0*t+f0*.03*(1-np.exp(-t/.03))))*np.exp(-t/(.24 if big else .13))*1.2+.5*np.sin(2*np.pi*f0*1.59*t)*np.exp(-t/.09)+bp(np.random.default_rng(sd).standard_normal(len(t)),200,2600)*np.exp(-t/.016)*1.1
    if i=='tubular_bells': return modes([f*.5,f,f*1.19,f*1.5,f*2,f*2.74,f*3.76,f*5.1],[.25,1,.28,.22,.55,.3,.2,.1],[2.2,1.8,1.1,.9,1.0,.6,.35,.2],3.2)*np.minimum(T(3.2)/.0015,1)
    if i in('string_ensemble_1','choir_aahs'):
        out=0
        for k,c in enumerate([-.006,-.0025,.001,.0045,.007]):
            w=wind(f*(1+c),d,.4,7 if i[0]=='s' else 9,.22,.35,.004,.01,0,24,sd+k); out=out+w
        if i[0]=='s': return lp(peak(out,900,1.2,.4),5200)
        r=np.zeros(len(out))
        for F,Q,G in [(700,7,1.),(1150,9,.55),(2700,14,.16),(3300,14,.08)]:
            from scipy.signal import iirpeak
            b,a=iirpeak(F,Q,fs=SR); r+=G*lfilter(b,a,out)
        return r+.12*lp(out,500)
def samp(i,m,dur):
    k=(i,m,round(dur,2))
    if k not in cache:
        y=np.asarray(note(i,m,dur),float); cache[k]=y/np.abs(y).max()
    return cache[k]
PL=('orchestral_harp','acoustic_guitar_nylon','dulcimer','timpani','taiko_drum','melodic_tom','tubular_bells')
class Cue:
    oct=0
    def __init__(s,L): s.d=np.zeros((int(L*SR),2))
    def add(s,i,notes,t,dur,g=.5,pan=0.,*a):
        for x in notes.split():
            for det in ((-1,1) if i in('trumpet','french_horn','trombone','brass_section') else (0,)):
                y=samp(i,midi(x)+(s.oct if i not in('tuba','timpani') else 0),dur).copy()
                if i in PL and i not in('timpani','taiko_drum','melodic_tom','tubular_bells'):
                    c=int((dur+.35)*SR)
                    if len(y)>c: y=y[:c]; q=int(.3*SR); y[-q:]*=np.linspace(1,0,q)
                p=pan+.25*det; o=int((t+rng.uniform(0,.012)+(.007 if det>0 else 0))*SR); e=min(len(s.d),o+len(y)); v=g*(.6 if det else 1)
                s.d[o:e,0]+=y[:e-o]*v*np.sqrt((1-p)/2); s.d[o:e,1]+=y[:e-o]*v*np.sqrt((1+p)/2)
    def roll(s,x,t,dur,g0,g1,rate=15):
        k=int(dur*rate)
        for j in range(k): s.add('timpani',x,t+j/rate,.4,g0+(g1-g0)*j/k,rng.uniform(-.1,.1))
    def cym(s,t,dur=2.2,g=.12,swell=0):
        L=int((dur+swell)*SR); a=bp(rng.standard_normal((L,2)),3200,13000); tt=np.arange(L)/SR; env=np.where(tt<swell,(tt/max(swell,1e-6))**2.5,np.exp(-(tt-swell)*4.2/dur)); o=int((t-swell)*SR); e=min(len(s.d),o+L); s.d[o:e]+=(a*env[:,None]*g)[:e-o]
    def out(s,name,wet=.28,rt=1.7):
        y=space(s.d,rt,wet,180,5200); y=np.tanh(y/np.abs(y).max()*1.3); save(y,name,-16,1.1)
# 1 fanfare
c=Cue(7.2); b=.17
c.roll('D2',0,.5,.25,.7)
for j,x in enumerate(['A4','A4','A4']): c.add('trumpet',x,.5+j*b,b*.8,.55); c.add('trumpet','F#4',.5+j*b,b*.8,.35,.3); c.add('french_horn','D4',.5+j*b,b*.8,.35,-.4)
T0=.5+3*b
for ch,mel,lo,dt,du in [('D4 F#4','D5','D3 A3',0,.62),('D4 G4','B4','G2 D3',.68,.32),('E4 G4','C#5','A2 E3',1.02,.32),('F#4 A4','D5','B2 F#3',1.36,.62),('G4 B4','E5','G2 D3',2.04,.62),('A4 C#5','E5','A2 E3',2.72,.62),('F#4 A4 D5','F#5','D2 D3 A3',3.4,2.0)]:
    if mel=='F#5': c.add('trumpet','D5',T0+dt,du,.6); c.add('trumpet','A4',T0+dt,du,.45,.3); c.add('brass_section','D4 F#4',T0+dt,du,.3)
    else: c.add('trumpet',mel,T0+dt,du*.95,.62)
    c.add('french_horn',' '.join(ch.split()[:2]),T0+dt,du*.95,.36,-.35); c.add('trombone',lo.split()[-1],T0+dt,du,.42,.3); c.add('tuba',lo.split()[0],T0+dt,du,.5); c.add('timpani',lo.split()[0],T0+dt,.6,.8)
c.cym(T0,1.4,.10); c.roll('A2',T0+2.72,.66,.3,.9); c.cym(T0+3.4,2.6,.16,.5); c.add('string_ensemble_1','D3 A3 D4 F#4',T0+3.4,2.2,.2)
c.out('1 - Banners High',.34,2.0)
# 1 fanfare, an octave lower (0.47.5: the game's victory.mp3); the tuba and timpani, already at the bottom, stay
c=Cue(7.2); c.oct=-12; b=.17
c.roll('D2',0,.5,.25,.7)
for j,x in enumerate(['A4','A4','A4']): c.add('trumpet',x,.5+j*b,b*.8,.55); c.add('trumpet','F#4',.5+j*b,b*.8,.35,.3); c.add('french_horn','D4',.5+j*b,b*.8,.35,-.4)
T0=.5+3*b
for ch,mel,lo,dt,du in [('D4 F#4','D5','D3 A3',0,.62),('D4 G4','B4','G2 D3',.68,.32),('E4 G4','C#5','A2 E3',1.02,.32),('F#4 A4','D5','B2 F#3',1.36,.62),('G4 B4','E5','G2 D3',2.04,.62),('A4 C#5','E5','A2 E3',2.72,.62),('F#4 A4 D5','F#5','D2 D3 A3',3.4,2.0)]:
    if mel=='F#5': c.add('trumpet','D5',T0+dt,du,.6); c.add('trumpet','A4',T0+dt,du,.45,.3); c.add('brass_section','D4 F#4',T0+dt,du,.3)
    else: c.add('trumpet',mel,T0+dt,du*.95,.62)
    c.add('french_horn',' '.join(ch.split()[:2]),T0+dt,du*.95,.36,-.35); c.add('trombone',lo.split()[-1],T0+dt,du,.42,.3); c.add('tuba',lo.split()[0],T0+dt,du,.5); c.add('timpani',lo.split()[0],T0+dt,.6,.8)
c.cym(T0,1.4,.10); c.roll('A2',T0+2.72,.66,.3,.9); c.cym(T0+3.4,2.6,.16,.5); c.add('string_ensemble_1','D3 A3 D4 F#4',T0+3.4,2.2,.2)
c.out('1 - Banners High (low)',.34,2.0)
# 2 tavern homecoming
c=Cue(7.6); q=.21; t0=.05
mel=[('D5',0,1),('F#5',1,1),('A5',2,2),('G5',4,1),('F#5',5,1),('E5',6,2),('F#5',8,1),('G5',9,1),('A5',10,2),('B5',12,1),('C#5',13,1),('D5',14,6)]
for x,s,d in mel:
    c.add('recorder',x,t0+s*q,d*q*.92,.42,.15); c.add('dulcimer',x.replace('5','4'),t0+s*q,d*q+.4,.42,-.3)
for s,ch in [(0,'D3 A3 D4 F#4'),(4,'G2 D3 B3 G4'),(6,'A2 E3 C#4 A4'),(8,'D3 A3 D4 F#4'),(10,'G2 D3 B3 G4'),(12,'A2 E3 C#4 A4'),(14,'D2 D3 A3 D4 F#4 A4 D5')]:
    for j,x in enumerate(ch.split()): c.add('orchestral_harp',x,t0+s*q+j*(.03 if s<14 else .06),1.8,.5,.3); c.add('acoustic_guitar_nylon',x,t0+s*q+j*.02,1.2,.32,-.2) if x[-1] in '34' else None
for s in range(0,14,2): c.add('melodic_tom','D3' if s%4==0 else 'A3',t0+s*q,.3,.28)
c.add('taiko_drum','D3',t0+14*q,1,.4); c.add('french_horn','D3 A3 D4',t0+14*q,1.9,.22); c.add('tubular_bells','D5',t0+14*q,2.5,.14)
for j,x in enumerate('A5 F#5 D5'.split()): c.add('orchestral_harp',x,t0+17*q+j*.16,2,.35,.3)
c.out('2 - Homecoming',.24,1.4)
# 3 war drums
c=Cue(6.8); e=.145
for bar in range(2):
    for s,g in [(0,1),(3,.5),(4,.7),(6,.5),(7,.6),(8,1),(11,.5),(12,.75),(13,.55),(14,.7),(15,.8)]:
        t=.05+(bar*16+s)*e*.9; c.add('taiko_drum','D3' if g>.8 else 'A3',t,.7,g*(.45+.2*bar),(-1)**s*.3); c.add('timpani','D2',t,.5,g*.4) if g>.7 else None
    t=.05+bar*16*e*.9
    c.add('french_horn','D3 A3' if bar==0 else 'D3 A3 D4',t,1.0,.42+.1*bar,-.3); c.add('trombone','C3 G3' if bar==0 else 'G3 B3',t+1.05,.95,.4+.1*bar,.3); c.add('tuba','D2' if bar==0 else 'G2',t,.9,.45)
T0=.05+32*e*.9; c.cym(T0,2.4,.15,.6)
c.add('trombone','D3 A3 D4',T0,1.7,.5,.3); c.add('french_horn','F#4 A4',T0,1.7,.45,-.3); c.add('trumpet','D5',T0,1.7,.5); c.add('tuba','D2',T0,1.7,.6); c.add('taiko_drum','D3 A2',T0,1.5,.8); c.add('timpani','D2',T0,1.2,.9)
c.out('3 - Drums of the Host')
# 4 hymn
c=Cue(9.2)
for t,ch,ba,h,d in [(0,'D4 F#4 A4','D3','A4',1.25),(1.2,'D4 G4 B4','G2','B4',1.25),(2.4,'E4 A4 C#5','A2','C#5',1.25),(3.6,'F#4 A4 D5','D2','D5',3.6)]:
    c.add('choir_aahs',ch,t,d+.2,.36,0); c.add('string_ensemble_1',ch+' '+ba,t,d+.2,.24,.2); c.add('french_horn',h.replace('5','4') if h!='D5' else 'D4 A4',t+.05,d,.42,-.3); c.add('tuba',ba,t,min(d,1.9),.35); c.add('timpani',ba,t,.9,.5)
    for j,x in enumerate(ch.split()+[ch.split()[0].replace('4','5')]): c.add('orchestral_harp',x,t+j*.11,1.6,.3,.4)
c.roll('A2',2.8,.8,.15,.7); c.cym(3.6,2.8,.13,.9); c.add('trumpet','A4 D5',3.6,2.2,.34); 
for j,x in enumerate(['D5','A4','D5']): c.add('tubular_bells',x,3.6+j*.75,2.6,.3,.2)
c.out('4 - A New Shore',.4,2.4)
# 5 bells over the city
c=Cue(7.0)
for j,x in enumerate(['D5','A4','F#4','D4']*2): c.add('tubular_bells',x,.05+j*.26,1,.34 if j%4 else .5,(-1)**j*.35)
for t,ch,ba,h,d in [(0.05,'D4 F#4 A4','D3','F#4',1.0),(1.09,'D4 G4 B4','G2','B4',.5),(1.61,'E4 A4 C#5','A2','C#5',.5),(2.13,'D4 F#4 A4 D5','D2','D5',2.6)]:
    c.add('french_horn',ch,t,d,.26,-.3); c.add('trombone',ba.replace('2','3'),t,d,.32,.3); c.add('tuba',ba,t,d*.9,.4); c.add('timpani',ba,t,1,.6); c.add('trumpet',h,t,d,.42); c.add('string_ensemble_1',ch,t,d+.2,.16,.1)
c.cym(2.13,2.6,.13,.5)
for j,x in enumerate(['D5','A4','D5','F#5']): c.add('tubular_bells',x,2.13+j*.5,2,.36,(-1)**j*.35)
c.out('5 - Bells of Fractus',.36,2.3)
