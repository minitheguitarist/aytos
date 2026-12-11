import sys,struct,collections,json
LAYERS=['ALT','0','ÇOKYOĞUN','ORTA','AZYOĞUN','YAZI','SINIR']
KIND={2:'cizgi',3:'daire',4:'yay',5:'yazi',6:'sembol',7:'poliline',9:'esyukselti_kompakt',10:'dikdortgen',13:'nokta',14:'son',15:'nitelikli_cizgi'}
def pstr(b,o,maxlen=255):
    n=b[o]; return b[o+1:o+1+min(n,maxlen)].decode('cp1254','replace')
def parse(path):
    d=open(path,'rb').read(); N=len(d); o=0x20de8
    out=[]; groups=0
    while o+5<=N:
        t=d[o]; L=struct.unpack_from('<I',d,o+1)[0]
        if t not in (0x15,0x16,0x21) or L==0 or o+5+L>N:
            # attribute blob after kind-15: skip to next valid
            p=o+1
            while p<N-5 and not (d[p] in(0x15,0x16) and 0<struct.unpack_from('<I',d,p+1)[0]<N and d[p+1+4] in KIND and d[p+5]==d[p+6]): p+=1
            if out: out[-1]['nitelik_ham']=d[o:p].decode('utf-8','replace')
            o=p; continue
        p=d[o+5:o+5+L]; o+=5+L
        if t==0x21: groups+=1; continue
        sh=0x1c if t==0x16 else 0
        k=p[0]; e={'tip':KIND.get(k,str(k)),'katman':LAYERS[p[2]] if p[2]<len(LAYERS) else p[2]}
        if k==14: continue
        by,bx=struct.unpack_from('<dd',p,3)   # (north, east)
        z=struct.unpack_from('<f',p,0x13)[0]
        bb=struct.unpack_from('<4d',p,0x2d)
        e['bbox']=bb
        if t==0x16: e['ad']=pstr(p,0x5c,16)
        T=0x51+sh
        if k==2:
            e['geom']=[(by,bx),struct.unpack_from('<dd',p,T)]
        elif k==7:
            s=0x6c+sh; e['geom']=[struct.unpack_from('<dd',p,s+i*24) for i in range((L-s)//24)]
            zs=[struct.unpack_from('<d',p,s+i*24+16)[0] for i in range((L-s)//24)]
            if any(zs): e['z']=max(zs)
        elif k==9:
            s=0x7d+sh; n=(L-s)//9; g=[]
            for i in range(n):
                fl,dy,dx=struct.unpack_from('<Bff',p,s+i*9); g.append((by+dy,bx+dx))
            e['geom']=g; e['z']=z
        elif k==5:
            h,a=struct.unpack_from('<ff',p,T); e['geom']=[(by,bx)]; e['yazi']=pstr(p,T+11); e['yukseklik']=h; e['aci']=a
        elif k==6:
            sc,a,no=struct.unpack_from('<ffH',p,T); e['geom']=[(by,bx)]; e['sembol_no']=no; e['olcek']=sc; e['aci']=a
        elif k==3:
            e['geom']=[(by,bx)]; e['yaricap']=struct.unpack_from('<d',p,T)[0]
        elif k==13:
            e['geom']=[(by,bx)]; e['nokta_adi']=pstr(p,T)
            if z: e['z']=z
        elif k==10:
            c=struct.unpack_from('<dd',p,len(p)-20); y0,x0=by,bx; y1,x1=c
            e['geom']=[(y0,x0),(y0,x1),(y1,x1),(y1,x0),(y0,x0)]
        else:
            e['geom']=[((bb[0]+bb[2])/2,(bb[1]+bb[3])/2)]
            if k==15: e['geom']=[(bb[0],bb[1]),(bb[2],bb[3])]
        out.append(e)
    return out,groups
if __name__=='__main__':
    import pickle
    ents,g=parse(sys.argv[1]); pickle.dump(ents,open('ents.pkl','wb'))
    print('nesne',len(ents),'grup',g)
    c=collections.Counter((e['katman'],e['tip']) for e in ents)
    for k,v in sorted(c.items(),key=lambda x:-x[1]): print(k,v)
    # validation: vertices within bbox (tol)
    bad=collections.Counter()
    for e in ents:
        if e['tip'] in('poliline','esyukselti_kompakt','cizgi'):
            y0,x0,y1,x1=e['bbox']
            if any(not(y0-0.5<=y<=y1+0.5 and x0-0.5<=x<=x1+0.5) for y,x in e['geom']): bad[e['tip']]+=1
    print('bbox disi',bad)
