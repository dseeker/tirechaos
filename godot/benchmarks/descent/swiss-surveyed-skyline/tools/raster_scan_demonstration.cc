#include <cstdio>
#include <vector>
#include <cmath>
#include <algorithm>
#include <cstdint>
#include <fstream>
struct V {float x,y,z,u,v;};
int main(int argc,char**argv){
 if(argc!=11)return 2;
 std::ifstream in(argv[1],std::ios::binary);
 uint32_t N,TW,TH;in.read((char*)&N,4);in.read((char*)&TW,4);in.read((char*)&TH,4);
 std::vector<V> vs(N);in.read((char*)vs.data(),N*sizeof(V));std::vector<uint8_t> tex(TW*TH*3);in.read((char*)tex.data(),tex.size());
 int W=atoi(argv[3]),H=atoi(argv[4]),side=atoi(argv[5]);float lo=atof(argv[6]),hi=atof(argv[7]),zlo=atof(argv[8]),zhi=atof(argv[9]);
 float pad=atof(argv[10]);std::vector<float> depth(W*H,-1e20f);std::vector<uint8_t> dst(W*H*4,0);
 auto project=[&](V a){float h=(side<2?a.x:a.y); if(side==1||side==2)h=lo+hi-h;float d=(side==0?a.y:(side==1?-a.y:(side==2?a.x:-a.x)));return V{(h-lo)/(hi-lo)*(W-2*pad)+pad,(zhi-a.z)/(zhi-zlo)*(H-2*pad)+pad,d,a.u,a.v};};
 for(uint32_t i=0;i+2<N;i+=3){V a=project(vs[i]),b=project(vs[i+1]),c=project(vs[i+2]);float x1=b.x-a.x,y1=b.y-a.y,x2=c.x-a.x,y2=c.y-a.y,den=x1*y2-y1*x2;if(std::abs(den)<1e-8)continue;
 int minx=std::max(0,(int)std::floor(std::min({a.x,b.x,c.x}))),maxx=std::min(W-1,(int)std::ceil(std::max({a.x,b.x,c.x}))),miny=std::max(0,(int)std::floor(std::min({a.y,b.y,c.y}))),maxy=std::min(H-1,(int)std::ceil(std::max({a.y,b.y,c.y})));
 for(int y=miny;y<=maxy;y++)for(int x=minx;x<=maxx;x++){float dx=x+.5f-a.x,dy=y+.5f-a.y,u=(dx*y2-dy*x2)/den,v=(x1*dy-y1*dx)/den;if(u<0||v<0||u+v>1)continue;float z=a.z+u*(b.z-a.z)+v*(c.z-a.z);int idx=y*W+x;if(z<depth[idx])continue;depth[idx]=z;float tu=a.u+u*(b.u-a.u)+v*(c.u-a.u),tv=a.v+u*(b.v-a.v)+v*(c.v-a.v);tu-=std::floor(tu);tv-=std::floor(tv);int tx=std::clamp((int)(tu*TW),0,(int)TW-1),ty=std::clamp((int)(tv*TH),0,(int)TH-1);int ti=(ty*TW+tx)*3;for(int k=0;k<3;k++)dst[idx*4+k]=tex[ti+k];dst[idx*4+3]=255;}
 }
 std::ofstream out(argv[2],std::ios::binary);out.write((char*)dst.data(),dst.size());
}
