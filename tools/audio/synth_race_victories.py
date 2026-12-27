"""Banners High for the Swamplings (drums) and Woodlings (harps), dry: no reverberation; every stroke is made anew.
python3 synth_race_victories.py <out folder>"""
import sys
import os
src=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'synth_sounds.py')).read()   # (its helpers)
exec(src[:src.index("save(gallop(.05")])
from scipy.signal import iirpeak
N=['C','Db','D','Eb','E','F','Gb','G','Ab','A','Bb','B']
hz=lambda s:440*2**((N.index(s[:-1].replace('F#','Gb').replace('C#','Db'))+12*(int(s[-1])+1)-69)/12)
up=lambda s,k=1:' '.join(x[:-1]+str(int(x[-1])+k) for x in s.split())
R=np.random.default_rng(5)
def reson(x,ps):
    y=0
    for f,q,g in ps: b,a=iirpeak(f,q,fs=SR); y=y+g*lfilter(b,a,x)
    return y
def drum(f,v,ring=1.,size=1.):
    """A tuned skin drum: a mallet's soft blow on a skin (its modes, those of a kettle or a tuned tom), the shell, the slap."""
    d=1.0*ring+.25; t=T(d); n=len(t); f*=2**(R.normal(0,4)/1200); pos=R.uniform(.55,.85)
    bend=1+.016*v*np.exp(-t/.028); ph=2*np.pi*np.cumsum(f*bend)/SR; y=np.zeros(n)
    for r,g,dc in [(1,1,.20),(1.504,.55*pos,.12),(1.98,.42,.10),(2.44,.26*pos,.07),(2.91,.2,.055),(3.45,.13,.04),(4.02,.1,.033),(4.6,.07,.027),(5.4,.05,.02)]:
        rr=r*(1+R.normal(0,.0025) if r>1 else 1); y+=g*(v**(.25*(r-1)))*R.uniform(.75,1.2)*np.sin(rr*ph+R.uniform(0,.5))*np.exp(-t/(dc*ring*R.uniform(.9,1.1)))
    nz=R.standard_normal(n); a=.0022*(1.6-.6*v); y*=1-np.exp(-t/a)
    slap=bp(nz,220,2800)*np.exp(-t/.009)*(1-np.exp(-t/.0008))*(1.25+1.3*v)+bp(nz,1800,6500)*np.exp(-t/.004)*(.35+.6*v); shell=reson(nz*np.exp(-t/.006),[(260*size,5,.8),(410*size,6,.6),(730*size,7,.35)])*.55
    skin=lp(nz,900)*np.exp(-t/.045)*.16
    return (y+slap+shell+skin)*v
def hand(f,v,kind):
    """A conga or bongo under the hand: open tone, or a muted slap."""
    t=T(.45); nz=R.standard_normal(len(t)); f*=1+R.normal(0,.012); dc=.10 if kind=='conga' else .05; m=R.random()<.3
    y=sum(g*np.sin(2*np.pi*f*r*(t+.012*(1-np.exp(-t/.012)))+R.uniform(0,.5))*np.exp(-t/(dc*k*(.35 if m else 1))) for r,g,k in [(1,1,1),(1.58,.5,.6),(2.13,.35,.45),(2.31,.22,.4),(2.9,.16,.3)])
    return (y*(1-np.exp(-t/.0008))+bp(nz,600,5200)*np.exp(-t/.0045)*(1.5 if m else .8)+reson(nz*np.exp(-t/.004),[(480,6,.5),(1100,7,.3)])*.4)*v
def big(v):
    t=T(1.1); nz=R.standard_normal(len(t)); f=58*(1+R.normal(0,.01))
    y=sum(g*np.sin(2*np.pi*f*r*(t+.035*v*(1-np.exp(-t/.03)))+R.uniform(0,.4))*np.exp(-t/k) for r,g,k in [(1,1.1,.2),(1.59,.7,.12),(2.14,.5,.08),(2.65,.3,.06),(3.6,.2,.04),(4.8,.14,.03)])
    return (y*(1-np.exp(-t/.002))+lp(nz,1400)*np.exp(-t/.014)*1.2+bp(nz,900,3500)*np.exp(-t/.005)*.35)*v
BODY=None
def body():
    global BODY
    if BODY is None:
        t=T(.09); r=np.random.default_rng(9); BODY=sum(g*np.sin(2*np.pi*f*t+r.uniform(0,6))*np.exp(-t/d) for f,g,d in [(118,.5,.03),(172,.8,.028),(236,1,.024),(317,.9,.02),(428,.8,.016),(560,.6,.013),(745,.5,.010),(980,.4,.008),(1330,.3,.006),(1900,.35,.004),(2700,.3,.003),(3900,.25,.002)]); BODY/=np.sqrt((BODY**2).sum())
    return BODY
def harp(f,v,d):
    """A gut string: plucked by a finger at a point along it, two swings at slightly different rates, a wooden soundboard."""
    n=int((d+.3)*SR); f*=2**(R.normal(0,1.5)/1200); out=np.zeros(n)
    for det,w,ag in [(0,1,1),(R.uniform(.3,.8),.45,1.9)]:
        P=SR/(f*2**(det/1200)); S=float(np.interp(f,[70,300,1200],[.5,.36,.22])); L=int(P-S); fr=P-S-L
        ln=int(P); ex=np.zeros(ln+2); p=R.uniform(.28,.42); k=np.arange(ln)/ln; tri=np.where(k<p,k/p,(1-k)/(1-p)); ex[:ln]=np.diff(np.append(tri,0)); ex[:ln]-=ex[:ln].mean()
        ex=lp(np.pad(ex,(0,60)),min(13000,(3800+f*6)*(.7+.6*v)),1); x=np.zeros(n); m=min(n,len(ex)); x[:m]=ex[:m]
        t60=float(np.interp(f,[70,150,300,600,1200],[7,5.5,3.8,2.2,1.1]))/ag; g=10**(-3*P/SR/t60)
        a=np.zeros(L+3); a[0]=1; c0=(1-S)*(1-fr); c1=(1-S)*fr+S*(1-fr); c2=S*fr; a[L]=-g*c0; a[L+1]=-g*c1; a[L+2]=-g*c2
        out+=w*lfilter([1.],a,x)
    out/=np.abs(out).max(); t=np.arange(n)/SR
    nail=bp(R.standard_normal(n),700,3500)*np.exp(-t/.005)*.09*v
    y=out+nail; y=.95*y+.42*fftconvolve(y,body())[:n]
    c=int(d*SR); y[c:]*=np.linspace(1,0,n-c)**2   # (the hand damps it)
    return y/np.abs(y).max()*v
class Mix:
    def __init__(s,L): s.d=np.zeros((int(L*SR),2))
    def put(s,y,t,pan=0,loose=.007):
        i=max(0,int((t+R.normal(0,loose))*SR)); e=min(len(s.d),i+len(y)); p=np.clip(pan,-.9,.9); s.d[i:e,0]+=y[:e-i]*np.sqrt((1-p)/2); s.d[i:e,1]+=y[:e-i]*np.sqrt((1+p)/2)
b=.17; T0=.5+3*b
CH=[('D3 F#3','D4','D2 A2',0,.62),('D3 G3','B3','G2 D3',.68,.32),('E3 G3','C#4','A2 E3',1.02,.32),('F#3 A3','D4','B2 F#3',1.36,.62),('G3 B3','E4','G2 D3',2.04,.62),('A3 C#4','E4','A2 E3',2.72,.62),('F#3 A3','F#4','D2 A2',3.4,2.0)]
m=Mix(7.0)
for j in range(7): m.put(big(.22+.07*j),.04+j*.068,R.uniform(-.2,.2))
for j in range(3): m.put(drum(hz('A3'),.8),.5+j*b); m.put(drum(hz('F#3'),.45),.5+j*b,.3); m.put(drum(hz('D3'),.5),.5+j*b,-.3); m.put(hand(330,.25,'bongo'),.5+j*b,.5)
for ch,mel,lo,dt,du in CH:
    t=T0+dt; last=du>1
    m.put(drum(hz(mel),1.15,1.25),t,.05,.004); m.put(drum(hz(up(mel)),.42,.8,1.4),t,.2,.005)
    for x in ch.split(): m.put(drum(hz(x),.4),t,-.35)
    m.put(drum(hz(lo.split()[0]),.85,1.5,.6),t,-.1); m.put(big(.85),t)
    if not last:
        k=int(round(du/b))
        for q in range(1,k): m.put(drum(hz(mel),R.uniform(.4,.52) if q%2==0 else R.uniform(.26,.36)),t+q*b,.05); m.put(hand(165 if q%2 else 118,R.uniform(.3,.45),'conga'),t+q*b,-.5); m.put(hand(330 if q%2 else 420,R.uniform(.14,.24),'bongo'),t+q*b+b/2,.5)
        m.put(hand(330,R.uniform(.14,.22),'bongo'),t+b/2,.5)
    else:
        for q in range(1,14): g=.62*(1-q/17)**1.2; m.put(drum(hz(mel if q%2 else 'D4'),g*R.uniform(.88,1.1)),t+q*b/1.5,.25*(-1)**q); m.put(hand(118 if q%3 else 165,g*.55,'conga'),t+q*b/1.5,-.5) 
        e=t+14*b/1.5+.09
        for x,g in [('D3',.6),('A3',.55),('D4',.7),('F#4',.85),('D2',1.)]: m.put(drum(hz(x),g,1.4),e,0,.003)
        m.put(big(1.1),e)
m.d=m.d[:int(6.9*SR)]; save(m.d,'Swampling victory - Banners High (drums, no echo)',-19,.25)
m=Mix(8.0)
for j,x in enumerate('D3 E3 F#3 G3 A3 B3 C#4 D4 E4 F#4 G4'.split()): m.put(harp(hz(x),.2+.025*j,.5),.02+j*.043,-.5+j*.09,.003)
for j in range(3): m.put(harp(hz('A3'),.6,.3),.5+j*b,.1); m.put(harp(hz('A4'),.5,.3),.5+j*b,.15); m.put(harp(hz('D3'),.35,.3),.5+j*b,-.3); m.put(harp(hz('F#3'),.35,.3),.5+j*b,-.3)
for ch,mel,lo,dt,du in CH:
    t=T0+dt
    if du<1:
        m.put(harp(hz(mel),1.,du+.12),t,.1,.004); m.put(harp(hz(up(mel)),.8,du+.12),t+.012,.18,.004)
        for j,x in enumerate(lo.split()): m.put(harp(hz(x),.55,du+.3),t+j*.024,-.4)
        for j,x in enumerate(ch.split()): m.put(harp(hz(x),.26,du),t+.03+j*.026,-.15)
        k=int(round(du/b)); arp=(ch+' '+up(ch)).split()
        for q in range(1,k): m.put(harp(hz(arp[(q*2)%len(arp)]),R.uniform(.18,.26),.3),t+q*b,.4); m.put(harp(hz(arp[(q*2+1)%len(arp)]),R.uniform(.13,.2),.3),t+q*b+b/2,.5)
    else:
        for j,x in enumerate('D2 A2 D3 F#3 A3 D4'.split()): m.put(harp(hz(x),.55,3.6),t+j*.034,-.45+.12*j,.004)
        m.put(harp(hz('F#4'),1.,3.6),t+.02,.1,.003); m.put(harp(hz('F#5'),.8,3.6),t+.03,.2,.003)
        for j,x in enumerate('A4 D5 F#5 A5 D6 A5 F#5 D5 A4 D5 F#5 A5 D6'.split()): m.put(harp(hz(x),.5*(1-j*.028),1.8),t+.42+j*(.1+.0022*j),.5*np.sin(j*.7))
        for j,x in enumerate('D3 A3 D4 A4 D5'.split()): m.put(harp(hz(x),.5,2.6),t+2.12+j*.045,-.3+.15*j,.004)
save(m.d,'Woodling victory - Banners High (harps, no echo)',-19,1.0)
