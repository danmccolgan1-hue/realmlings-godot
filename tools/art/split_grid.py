import sys
from PIL import Image
def runs(flags):
    r=[];i=0
    while i<len(flags):
        if flags[i]:
            s=i
            while i<len(flags) and flags[i]: i+=1
            r.append((s,i))
        else: i+=1
    return r
def grid(path):
    im=Image.open(path).convert('RGBA'); a=im.getchannel('A'); W,H=im.size
    rows=runs([any(a.getpixel((x,y))>40 for x in range(W)) for y in range(H)])
    out=[]
    for y0,y1 in rows:
        band=im.crop((0,y0,W,y1)); ba=band.getchannel('A')
        cols=runs([any(ba.getpixel((x,y))>40 for y in range(band.height)) for x in range(W)])
        out.append([(x0,y0,x1,y1) for x0,x1 in cols])
    return im,out
if __name__=='__main__':
    for p in sys.argv[1:]:
        im,g=grid(p); print(p,[[ (b[2]-b[0],b[3]-b[1]) for b in r] for r in g])
