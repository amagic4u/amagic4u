# Independent re-derivation of the expected screen angle of ground directions under the design camera.
# Pure python, no engine. Conventions: Babylon.js left-handed, Y up, ground plane XZ, ArcRotateCamera.
import math
def terrain(x,z): return 1.2*math.sin(x*0.15)*math.cos(z*0.12)+0.6*math.sin(x*0.31+z*0.27)
def sub(a,b): return tuple(x-y for x,y in zip(a,b))
def cross(a,b): return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])
def dot(a,b): return sum(x*y for x,y in zip(a,b))
def norm(a): n=math.sqrt(dot(a,a)); return tuple(x/n for x in a)
def camera(alpha,beta,radius,target):
    # ArcRotateCamera position: target + radius*(cos(alpha) sin(beta), cos(beta), sin(alpha) sin(beta))
    eye=(target[0]+radius*math.cos(alpha)*math.sin(beta), target[1]+radius*math.cos(beta), target[2]+radius*math.sin(alpha)*math.sin(beta))
    z=norm(sub(target,eye)); x=norm(cross((0,1,0),z)); y=cross(z,x)   # lookAtLH basis; x = screen right, y = screen up, z = forward
    return eye,x,y,z
def project(p,cam,fov,W,H):
    eye,x,y,z=cam; r=sub(p,eye); xc,yc,zc=dot(r,x),dot(r,y),dot(r,z)
    ys=1/math.tan(fov/2); xs=ys/(W/H)         # vertical fov (Babylon default), aspect = W/H
    nx,ny=xc*xs/zc, yc*ys/zc
    return ((nx*0.5+0.5)*W, (1-(ny*0.5+0.5))*H)
def screen_angle(p,d,cam,fov,W,H,length=1.0):
    a=project(p,cam,fov,W,H); b=project((p[0]+d[0]*length,p[1],p[2]+d[2]*length),cam,fov,W,H)
    return math.degrees(math.atan2(-(b[1]-a[1]), b[0]-a[0]))
if __name__=='__main__':
    K=math.sqrt(0.5); A=-3*math.pi/4; B=0.95; R=16; FOV=0.8
    P=(0.0,terrain(0,-5),-5.0); T=(P[0],P[1]+1.0,P[2])      # same aim as the measurement (target = player feet + 1 m)
    dirs={'up':(K,0,K),'down':(-K,0,-K),'left':(-K,0,K),'right':(K,0,-K),'up+right':(1,0,0),'up+left':(0,0,1),'down+right':(0,0,-1),'down+left':(-1,0,0)}
    for W,H in((960,540),(320,180)):
        cam=camera(A,B,R,T); print(W,H,{k:round(screen_angle(P,v,cam,FOV,W,H),3) for k,v in dirs.items()})
    cam=camera(A,B,R,T)
    # infinitesimal (length -> 0) and on-axis (point exactly at target) limit: tan(theta)=cos(beta)
    P0=T; print('on-axis infinitesimal up+right:',round(screen_angle(P0,dirs['up+right'],cam,FOV,960,540,1e-6),4),' atan(cos beta)=',round(math.degrees(math.atan(math.cos(B))),4))
    print('feet point, infinitesimal:',round(screen_angle(P,dirs['up+right'],cam,FOV,960,540,1e-6),4))
    for b in (0.7,0.8,0.95,1.1):
        cam=camera(A,b,R,T); print('beta',b,'up+right len1:',round(screen_angle(P,dirs['up+right'],cam,FOV,960,540),3),' on-axis infinitesimal:',round(screen_angle(T,dirs['up+right'],cam,FOV,960,540,1e-6),3),' atan(cos b):',round(math.degrees(math.atan(math.cos(b))),3))
    # boot camera (measured) for comparison: alpha -2.487641869697324 beta 0.9637954287829291
    cam=camera(-2.487641869697324,0.9637954287829291,16,T); print('boot cam (as measured, aimed at P):',{k:round(screen_angle(P,v,cam,FOV,960,540),3) for k,v in dirs.items()})
