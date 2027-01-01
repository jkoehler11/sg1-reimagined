import sys,glob,os,numpy as np
import mediapipe as mp, cv2
from mediapipe.tasks import python as P
from mediapipe.tasks.python import vision as V
root=sys.argv[1]; model=sys.argv[2]
o=V.FaceLandmarkerOptions(base_options=P.BaseOptions(model_asset_path=model),num_faces=4,min_face_detection_confidence=0.3,min_face_presence_confidence=0.3,output_facial_transformation_matrixes=True)
L=V.FaceLandmarker.create_from_options(o); out={}; tiles={}
for f in sorted(glob.glob(root+'/*/[0-9][0-9]')):
    w=os.path.relpath(f,root); im=cv2.imread(f)
    if im is None: print(w,'unreadable'); continue
    def find(im,x0=0,y0=0):
        r=L.detect(mp.Image(image_format=mp.ImageFormat.SRGB,data=cv2.cvtColor(im,cv2.COLOR_BGR2RGB).copy()))
        return [(np.array([[p.x*im.shape[1]+x0,p.y*im.shape[0]+y0,p.z*im.shape[1]] for p in l]),np.array(m)) for l,m in zip(r.face_landmarks,r.facial_transformation_matrixes)]
    hit=find(im)
    if not hit:                                            # small faces: in parts, enlarged
        H,W=im.shape[:2]
        for sx in (0,.25,.5):
            for sy in (0,.3):
                c=im[int(sy*H):int((sy+.6)*H),int(sx*W):int((sx+.5)*W)]
                hit+=find(cv2.resize(c,None,fx=2,fy=2)) and [((p/2+[int(sx*W),int(sy*H),0]),m) for p,m in find(cv2.resize(c,None,fx=2,fy=2))]
    if not hit: print(w,'no face'); continue
    hit.sort(key=lambda h:-np.ptp(h[0][:,1])); p,m=hit[0]
    R=m[:3,:3]/np.linalg.norm(m[:3,0]); yaw=np.degrees(np.arctan2(R[0,2],R[2,2])); pitch=np.degrees(np.arcsin(-R[1,2])); roll=np.degrees(np.arctan2(R[1,0],R[1,1]))
    size=np.ptp(p[:,1]); print(w,'faces',len(hit),'height %d px yaw %.0f pitch %.0f roll %.0f'%(size,yaw,pitch,roll)); out[w]=p
    c=p[:,:2].mean(0); s=size*0.95; x0,y0=(c-s).astype(int); a=cv2.copyMakeBorder(im,int(2*s),int(2*s),int(2*s),int(2*s),cv2.BORDER_CONSTANT); a=a[y0+int(2*s):y0+int(4*s),x0+int(2*s):x0+int(4*s)].copy()
    a=cv2.resize(a,(420,420)); 
    for q in (p[:,:2]-[x0,y0])*420/(2*s): cv2.circle(a,tuple(int(v) for v in q),1,(0,255,0),-1)
    cv2.putText(a,'%s y%.0f'%(w,yaw),(6,20),0,.6,(255,255,255),2); tiles.setdefault(w.split('/')[0],[]).append(a)
np.savez(root+'/points.npz',**{k.replace('/','_'):v for k,v in out.items()})
for w,t in tiles.items():
    n=7; t+= [np.zeros((420,420,3),np.uint8)]*(-len(t)%n); cv2.imwrite(root+'/../pts_%s.jpg'%w,np.vstack([np.hstack(t[i:i+n]) for i in range(0,len(t),n)]))
