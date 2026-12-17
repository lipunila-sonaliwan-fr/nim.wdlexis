#!/usr/bin/env python3
# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
"""Référence du paquet vision : le même pipeline (paume -> main) en Python, avec onnxruntime,
numpy et OpenCV. Il a servi à vérifier mains.nim : sur les mêmes images, les points trouvés par
le paquet vision sont identiques au dixième de pixel près.

    python3 vision_reference.py palm_detection_barracuda.onnx hand_landmark.onnx image.png [-11|01] [01|-11]

Écrit image_reference.png (squelettes) et affiche paumes, présence, main droite et points.
"""
import onnxruntime as ort, numpy as np, cv2, glob, sys, math
ort.set_default_logger_severity(3)

def ancres(taille):
    res=[]
    strides=[8,16,16,16]
    i=0
    while i<len(strides):
        s=strides[i]; n=0
        j=i
        while j<len(strides) and strides[j]==s: n+=2; j+=1
        fm=taille//s
        for y in range(fm):
            for x in range(fm):
                for _ in range(n): res.append(((x+0.5)/fm,(y+0.5)/fm))
        i=j
    return np.array(res,np.float32)

class Pipeline:
    def __init__(s, palm, main, norm_p, norm_m):
        s.p=ort.InferenceSession(palm,providers=['CPUExecutionProvider'])
        s.m=ort.InferenceSession(main,providers=['CPUExecutionProvider'])
        sh=s.p.get_inputs()[0].shape; s.pnchw=sh[1]==3; s.ps=sh[2] if s.pnchw else sh[1]
        sh=s.m.get_inputs()[0].shape; s.mnchw=sh[1]==3; s.ms=sh[2] if s.mnchw else sh[1]
        s.an=ancres(s.ps); s.np_=norm_p; s.nm=norm_m
    def norm(s,x,mode): return x/255.0 if mode=='01' else x/127.5-1
    def paumes(s,img,seuil=0.5):
        h,w=img.shape[:2]; S=s.ps; r=S/max(h,w); nw,nh=int(round(w*r)),int(round(h*r))
        can=np.zeros((S,S,3),np.uint8); l=(S-nw)//2; t=(S-nh)//2
        can[t:t+nh,l:l+nw]=cv2.resize(img,(nw,nh),interpolation=cv2.INTER_LINEAR)
        x=s.norm(cv2.cvtColor(can,cv2.COLOR_BGR2RGB).astype(np.float32),s.np_)
        x=x.transpose(2,0,1)[None] if s.pnchw else x[None]
        out=s.p.run(None,{s.p.get_inputs()[0].name:x})
        reg=[o for o in out if o.shape[-1]==18][0][0]; cls=[o for o in out if o.shape[-1]==1][0][0,:,0]
        sc=1/(1+np.exp(-np.clip(cls,-80,80)))
        cand=[]
        for i in np.where(sc>seuil)[0]:
            ax,ay=s.an[i]; d=reg[i]
            cx=ax+d[0]/S; cy=ay+d[1]/S; bw=d[2]/S; bh=d[3]/S
            kp=[(ax+d[4+2*k]/S, ay+d[5+2*k]/S) for k in range(7)]
            # repère du carré -> image
            def ver(px,py): return ((px*S-l)/r,(py*S-t)/r)
            x0,y0=ver(cx-bw/2,cy-bh/2); x1,y1=ver(cx+bw/2,cy+bh/2)
            cand.append((float(sc[i]),[x0,y0,x1,y1],[ver(*p) for p in kp]))
        cand.sort(key=lambda c:-c[0]); garde=[]
        for c in cand:
            if all(iou(c[1],g[1])<0.3 for g in garde): garde.append(c)
        return garde
    def main(s,img,paume):
        sc,box,kp=paume
        p0=np.array(kp[0]); p2=np.array(kp[2])
        ang=math.pi/2-math.atan2(-(p2[1]-p0[1]),p2[0]-p0[0])
        ang=ang-2*math.pi*math.floor((ang+math.pi)/(2*math.pi))
        # boîte des points de la paume, tournée
        c,sn=math.cos(ang),math.sin(ang)
        cx,cy=(box[0]+box[2])/2,(box[1]+box[3])/2
        rot=[(c*(x-cx)+sn*(y-cy), -sn*(x-cx)+c*(y-cy)) for x,y in kp]  # repère tourné de -ang (main verticale)
        xs=[p[0] for p in rot]; ys=[p[1] for p in rot]
        bx0,bx1,by0,by1=min(xs),max(xs),min(ys),max(ys)
        bw,bh=bx1-bx0,by1-by0
        # décalage (0,-0.4) et agrandissement 3 (MediaPipe / opencv_zoo)
        by0+= -0.4*bh; by1+= -0.4*bh
        mx,my=(bx0+bx1)/2,(by0+by1)/2; cote=max(bw,bh)*3
        # centre dans l'image
        icx=cx+c*mx-sn*my; icy=cy+sn*mx+c*my
        # transformation : pixel (u,v) du carré M x M -> image
        M=s.ms; k=cote/M
        A=np.array([[c*k,-sn*k,icx-(c*k*M/2)+(sn*k*M/2)],[sn*k,c*k,icy-(sn*k*M/2)-(c*k*M/2)]],np.float32)
        crop=cv2.warpAffine(img,A,(M,M),flags=cv2.WARP_INVERSE_MAP|cv2.INTER_LINEAR,borderValue=(0,0,0))
        x=s.norm(cv2.cvtColor(crop,cv2.COLOR_BGR2RGB).astype(np.float32),s.nm)
        x=x.transpose(2,0,1)[None] if s.mnchw else x[None]
        out=s.m.run(None,{s.m.get_inputs()[0].name:x})
        l63=[o for o in out if o.size==63]; l1=[o for o in out if o.size==1]
        lm=l63[0].reshape(21,3); pres=float(l1[0].ravel()[0]); hand=float(l1[1].ravel()[0]) if len(l1)>1 else 0.5
        if pres<0 or pres>1: pres=1/(1+math.exp(-pres))
        pts=[(A[0,0]*u+A[0,1]*v+A[0,2], A[1,0]*u+A[1,1]*v+A[1,2], zz*k) for u,v,zz in lm]
        return pres,hand,pts,crop

def iou(a,b):
    ix=max(0,min(a[2],b[2])-max(a[0],b[0])); iy=max(0,min(a[3],b[3])-max(a[1],b[1]))
    i=ix*iy; u=(a[2]-a[0])*(a[3]-a[1])+(b[2]-b[0])*(b[3]-b[1])-i
    return i/u if u>0 else 0

LI=[(0,1),(1,2),(2,3),(3,4),(0,5),(5,6),(6,7),(7,8),(5,9),(9,10),(10,11),(11,12),(9,13),(13,14),(14,15),(15,16),(13,17),(17,18),(18,19),(19,20),(0,17)]
if __name__ == '__main__':
    palm, main, image = sys.argv[1:4]
    norm_p = sys.argv[4] if len(sys.argv) > 4 else '-11'
    norm_m = sys.argv[5] if len(sys.argv) > 5 else '01'
    P = Pipeline(palm, main, norm_p, norm_m)
    img = cv2.imread(image)
    out = img.copy()
    for p in P.paumes(img)[:2]:
        pres, hand, pts, crop = P.main(img, p)
        print('paume %.2f présence %.3f droite %.3f poignet %.1f,%.1f index %.1f,%.1f' % (p[0], pres, hand, pts[0][0], pts[0][1], pts[8][0], pts[8][1]))
        for a, b in LI:
            cv2.line(out, (int(pts[a][0]), int(pts[a][1])), (int(pts[b][0]), int(pts[b][1])), (0, 255, 0), 3)
    cv2.imwrite('image_reference.png', out)
