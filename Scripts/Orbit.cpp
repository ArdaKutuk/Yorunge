// Orthographic sphere and tilted annular disk. No external textures.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <vector>
#include <dispatch/dispatch.h>
using namespace std;
using F=float;
struct V {
 F r,g,b;
 V operator+(V v)const{return {r+v.r,g+v.g,b+v.b};}
 V operator*(F v)const{return {r*v,g*v,b*v};}
};
F clamp01(F v){return max(0.f,min(1.f,v));}
F mix(F a,F b,F t){return a+(b-a)*t;}
V mix(V a,V b,F t){return a*(1-t)+b*t;}
F smooth(F v){v=clamp01(v);return v*v*(3-2*v);}
F curve(F a,F b,F v){return smooth((v-a)/(b-a));}
F sq(F x){return x*x;}
F rand2(int x,int y){
 uint32_t i=uint32_t(x)*0x7feb352du+uint32_t(y)*0x846ca68bu;
 i=(i^(i>>16))*0x21f0aaadu; i=(i^(i>>15))*0x735a2d97u;
 return (i^(i>>15))*2.3283064e-10f;
}
F noise(F x,F y){
 int i=floorf(x),j=floorf(y);F a=smooth(x-i),b=smooth(y-j);
 return mix(mix(rand2(i,j),rand2(i+1,j),a),mix(rand2(i,j+1),rand2(i+1,j+1),a),b);
}
F clouds(F x,F y){
 F a=.51f,n=0;
 for(int i=0;i<6;i++){n+=noise(x,y)*a;a*=.51f;F z=x*1.64f-y*1.14f;y=1.14f*x+1.64f*y+23;x=z;}
 return n;
}
F stars(F x,F y,F scale,F t){
 x=x*scale+4.71f;y=y*scale-3.35f;
 int i=floorf(x),j=floorf(y);
 F size=rand2(i,j);
 if(size<.57f)return 0;
 F dx=x-i-.14f-.72f*rand2(i+45,j),dy=y-j-.14f-.72f*rand2(i,j+235);
 F d=dx*dx+dy*dy;
 F mag=powf(size,9)*(.87f+.13f*sinf(6*t+i*10+j));
 F flare=(size>.972f ? .28f*expf(-d*55)*(.02f/(.02f+fabsf(dx))+.02f/(.02f+fabsf(dy))):0);
 return mag*(1.65f*expf(-d*2200)+flare);
}
// A simplified orbital mark for the Dock. All dimensions are relative to the canvas.
V emblem(F x,F y,F px){
 const F co=.88295f,sn=.46947f;
 F a=x*co-y*sn,b=x*sn+y*co;
 F r=hypotf(a,b);
 F border=powf(powf(fabsf(x),5)+powf(fabsf(y),5),.2f);
 V dark={.014f,.081f,.075f},green={.057f,.304f,.223f};
 V col=mix(green,dark,curve(-.45f,.28f,y+x*.47f));
 col=col+V{.11f,.46f,.24f}*(.42f*expf(-sq((x-.3f)*5)-sq((y-.39f)*6)));
 col=col+V{.15f,.41f,.26f}*(.55f*expf(-sq((x+.22f)*5)-sq((y+.4f)*7)));
 col=col+V{.45f,.75f,.53f}*((.52f-y)*.63f*expf(-sq((border-.417f)*280)));
 col=col+V{.12f,.37f,.23f}*(.38f*expf(-sq((border-.412f)*50)));
 // Projected circular orbit with constant apparent stroke width.
 F d=hypotf(a/.385f,b/.111f);
 F dist=(d-1)*d/max(.001f,hypotf(a/sq(.385f),b/sq(.111f)));
 V pearl=mix(V{.67f,1,.79f},V{1,1,.82f},curve(-.34f,.25f,a));
 col=col+V{.19f,.64f,.42f}*(.25f*expf(-fabsf(dist)*36));
 F stroke=curve(.018f+px,.018f-px,fabsf(dist));
 if(b<0)col=mix(col,pearl,stroke);
 const F radius=.252f;
 F z=sqrtf(max(0.f,1-sq(r/radius)));
 F light=clamp01(.23f+(-.43f*x-.81f*y)/radius+.49f*z);
 V sphere=mix(V{.014f,.285f,.222f},V{.26f,.875f,.60f},curve(0,.68f,light));
 sphere=mix(sphere,V{.891f,1,.637f},curve(.6f,1.1f,light));
 F latitude=b-.047f*z;
 sphere=sphere+V{.15f,.09f,.08f}*(curve(-.09f,-.092f,latitude)*.7f+curve(.02f,.018f,latitude)*.32f);
 sphere=sphere+V{.28f,.52f,.37f}*(powf(1-z,2)*.76f);
 sphere=sphere*(1-.41f*expf(-sq((b-.111f*sqrtf(max(0.f,1-sq(a/.385f)))-.033f)*50)));
 col=mix(col,sphere,curve(radius+px,radius-px,r));
 if(b>=0)col=mix(col,pearl,stroke);
 F moon=hypotf(x-.210f,y+.278f);
 col=col+V{.39f,.73f,.21f}*(.58f*expf(-sq(moon*15)));
 col=mix(col,V{.932f,1,.684f},curve(.046f+px,.046f-px,moon));
 return col;
}
int main(int argc,char **argv){
 int w=atoi(argv[1]),h=atoi(argv[2]),count=atoi(argv[3]),mode=atoi(argv[4]);
 vector<unsigned char> pixels(w*h*3);
 auto data=pixels.data();
 for(int frame=0;frame<count;frame++){
  F t=count==1?1.f:frame/F(count-1);
  F ease=1-powf(1-t,4);
  F radius=mode==1?.424f:mode==2?.268f:.225f+.78f*powf(1-t,5);
  F cx=mode==1?.734f:.5f;
  F cy=mode==1?.50f:mode==2?.5f:.399f+.25f*(1-ease);
  F theta=mode==1?.30f:.41f+.43f*(1-ease);
  F co=cosf(theta),sn=sinf(theta),slope=.228f+.095f*(1-ease);
  F px=1/(radius*h);
  dispatch_apply(h,dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^(size_t j){
   for(int i=0;i<w;i++){
    F u=(i+.5f)/w,v=(j+.5f)/h;
    F x=(u-cx)*w/h,y=v-cy,X=x/radius,Y=y/radius;
    F a=X*co-Y*sn,b=X*sn+Y*co;
    F r2=X*X+Y*Y,r=sqrtf(r2),edge=r-1;
    F grain=rand2(i,j)-.5f;
    if(mode==2){
      V mark=emblem(x,y,.8f/h);
      int offset=(j*w+i)*3;
      for(F channel:{mark.r,mark.g,mark.b})data[offset++]=255*clamp01(channel+grain*.006f);
      continue;
    }
    F qx=x*1.25f+t*.04f+14,qy=y*1.45f+3.4f-t*.032f;
    F n=clouds(qx*2.4f,qy*2.4f);
    F mist=clouds(qx*5+n*2.4f,qy*6+n*2.4f);
    F band=expf(-sq((y+.33f*x+.12f+(.5f-n)*.55f)*3.3f));
    F fall=expf(-fabsf(x)*1.4f);
    V base=V{.031f,.029f,.084f}+V{.13f,.066f,.28f}*(fall*(.33f+n));
    V haze=mix(V{.20f,.18f,.91f},V{.78f,.19f,.52f},curve(-.52f,.95f,x+mist-.5f));
    V col=base+haze*(fall*(band*(.20f+powf(mist,3)*2.1f)+powf(n,4)*.98f));
    F st=stars(x+t*.012f,y,25,t)+stars(x*.94f,y+t*.018f,48,t)*.62f+stars(x-t*.034f,y,11,t)*.82f;
    col=col+V{.9f,.91f,1}*st;
    F sun=clamp01(.45f-.43f*X-.47f*Y);
    F bloom=expf(-max(0.f,edge)*4);
    col=col+V{.54f,.34f,1}*bloom*(.28f+sun*.68f);
    col=col+V{.86f,.79f,1}*(expf(-fabsf(edge)*31)*(.25f+.7f*sun));
    // A rotating sphere with turbulent latitudinal bands and illuminated limb.
    if(r<1+px){
     F z=sqrtf(max(0.f,1-r2));
     F longitude=atan2f(a,z)+t*.56f;
     F lat=b-.15f*z;
     F field=clouds(longitude*2+6,lat*6.5f+7);
     F wisps=clouds(longitude*4,lat*25+field*2.1f);
     F swirls=clouds(longitude*9,lat*66+field*6+wisps*1.7f);
     F incidence=-X*.69f-Y*.59f-z*.40f;
     F light=powf(clamp01(incidence+.10f),.69f);
     F limb=powf(1-z,3);
     V atmosphere=mix(V{.28f,.19f,.79f},V{.85f,.67f,1},clamp01(wisps*.78f+swirls*.7f+field*.8f-.56f));
     V night=V{.018f,.013f,.062f}+V{.14f,.074f,.29f}*(.32f+.46f*field+.3f*swirls)*(.45f+.55f*sun);
     V sphere=night+atmosphere*(light*(.46f+.52f*field+.42f*swirls));
     sphere=sphere+V{.5f,.46f,.91f}*(limb*(.42f+sun));
     sphere=sphere+V{.95f,.44f,.26f}*(powf(clamp01(.48f*X-.81f*Y+.15f),3)*powf(1-z,1.2f));
     sphere=sphere+V{.53f,.42f,.98f}*(expf(-fabsf(b-.3f*z)*17)*.3f);
     col=mix(col,sphere,curve(1+px,1-px,r));
    }
    // Rings at different depths pass in front of and behind the sphere.
    F sy=b/slope,rho=sqrtf(a*a+sy*sy);
    if(b>=0 || r>=1){
      F wave=atan2f(sy,a);
      F dust=noise(rho*158,wave*24-t*18);
      F density=.22f+.40f*noise(rho*76,1)+.21f*sinf(167*rho)+dust*.31f;
      F body=curve(1.24f,1.4f,rho)*curve(2.13f,1.85f,rho);
      F rings=body*density*(.68f+.22f*sinf(40*rho)+.1f*sinf(240*rho));
      F glint=0;
      for(F k:{1.24f,1.41f,1.64f,1.705f,1.88f,2.085f,2.39f}){
        F dist=fabsf(rho-k);
        F value=(k==1.705f || k==2.085f)?1:.48f;
        glint+=value*(.86f*expf(-dist*119)+.19f*expf(-dist*22));
      }
      F hit=expf(-sq((wave-2.63f+.65f*t)*3))+.75f*expf(-sq((wave-.54f)*5));
      V ice=mix(V{.50f,.40f,1},V{1,.66f,.59f},curve(.16f,1.72f,a+.9f*hit));
      col=col+ice*((rings+glint)*(.66f+hit)*(.9f+grain*.25f))+V{.28f,.22f,.38f}*(glint+hit*rings);
    }
    F phi=3.48f-t*3.06f;
    F dx=a-2.085f*cosf(phi),dy=b-slope*2.085f*sinf(phi);
    F spot=sqrtf(dx*dx+dy*dy);
    col=col+V{1,.76f,.49f}*(expf(-spot*13)+1.65f*expf(-spot*45));
    // Small moons follow independent orbits.
    for(int m=0;m<2;m++){
     F alpha=m ? t*.45f+2.43f : t*1.36f-1.69f;
     F xx=X-cosf(alpha)*(m?2.58f:1.69f),yy=Y-sinf(alpha)*(m?.92f:1.7f);
     F mr=m?.126f:.068f,rr=sqrtf(xx*xx+yy*yy)/mr;
     if(rr<1){
       F side=clamp01((xx*.74f-yy*.55f)/mr+.12f*sqrtf(1-rr*rr));
       col=V{.065f,.032f,.154f}+V{.75f,.6f,1}*side+V{.52f,.41f,.74f}*powf(rr,10);
     }
    }
    F brightness=mode==1?.13f+.87f*curve(.19f,.61f,u):.12f+.88f*curve(0,.15f,t);

    col=mix(V{.049f,.045f,.106f},col,brightness);
    // Emerald sky, mint atmosphere and warm glints.
    col=V{col.r*.64f+col.g*.22f+col.b*.035f,col.b*.77f+col.g*.35f,col.b*.55f+col.g*.33f};
    F vignette=1-.18f*sq(2*v-1)-.08f*sq(2*u-1);
    int pos=(j*w+i)*3;
    for(F color:{col.r,col.g,col.b})data[pos++]=255*clamp01(color*vignette+grain*.023f);
   }
  });
  fwrite(data,1,pixels.size(),stdout);
 }
}
