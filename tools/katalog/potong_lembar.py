from PIL import Image
import numpy as np
from scipy import ndimage
A=''
def clean(a):
    al=a[...,3]>128
    rgb=a[...,:3].astype(float)
    dark=al&(rgb.sum(-1)<230)
    closed=ndimage.binary_closing(dark,np.ones((5,5)),iterations=1)
    inside=ndimage.binary_fill_holes(closed|dark)
    core=ndimage.binary_dilation(inside,iterations=2)
    mx=rgb.max(-1); mn=rgb.min(-1); sat=(mx-mn)/np.maximum(mx,1)
    fringe=al&~core&((sat>0.5)|(a[...,3]<230))
    keep=al&~fringe
    # lubang transparan di dalam gambar (warna asli masih ada) -> isi kembali
    holes=ndimage.binary_fill_holes(keep)&~keep
    keep=keep|(holes&(rgb.sum(-1)>40))
    out=a.copy(); out[...,3]=np.where(keep,255,0)
    return out
def sheet(fn,rows,cols,pad=2):
    im=np.array(Image.open(A+fn).convert('RGBA'))
    H,W=im.shape[:2]
    al=im[...,3]>128
    lab,n=ndimage.label(ndimage.binary_dilation(al,iterations=3))
    cells=[[None]*cols for _ in range(rows)]
    objs=ndimage.find_objects(lab)
    groups={}
    for i,o in enumerate(objs):
        sz=(lab[o]==i+1).sum()
        if sz<60: continue
        cy=(o[0].start+o[0].stop)/2; cx=(o[1].start+o[1].stop)/2
        r=min(rows-1,int(cy/(H/rows))); c=min(cols-1,int(cx/(W/cols)))
        groups.setdefault((r,c),[]).append(i+1)
    out=[]
    for r in range(rows):
        for c in range(cols):
            ids=groups.get((r,c),[])
            m=np.isin(lab,ids)&al
            ys,xs=np.nonzero(m)
            if len(ys)==0: out.append(None); continue
            y0,y1,x0,x1=ys.min(),ys.max()+1,xs.min(),xs.max()+1
            a=im[y0:y1,x0:x1].copy(); a[...,3]=np.where(m[y0:y1,x0:x1],a[...,3],0)
            out.append(Image.fromarray(clean(a)))
    return out
def preview(lst,cols,name):
    s=160; W=cols*s; H=((len(lst)+cols-1)//cols)*s
    bg=Image.new('RGBA',(W,H),(70,150,90,255))
    for i,im in enumerate(lst):
        if im is None: continue
        t=im.copy(); t.thumbnail((s-10,s-10))
        bg.alpha_composite(t,((i%cols)*s+5,(i//cols)*s+5))
    bg.convert('RGB').save(name)
