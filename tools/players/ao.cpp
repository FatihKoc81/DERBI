// Köşe başına ortam kapanması (kosinüs ağırlıklı, en çok 0.22 m). g++ -O2 -o ao ao.cpp
#include <cstdio>
#include <vector>
#include <cmath>
#include <algorithm>
#include <random>
struct V{float x,y,z;};
static V operator-(V a,V b){return{a.x-b.x,a.y-b.y,a.z-b.z};} static V operator+(V a,V b){return{a.x+b.x,a.y+b.y,a.z+b.z};} static V operator*(V a,float k){return{a.x*k,a.y*k,a.z*k};}
static float dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;} static V cr(V a,V b){return{a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x};}
static V nz(V a){float l=sqrtf(dot(a,a));return l>0?a*(1/l):V{0,1,0};}
int n,m; std::vector<V> P,N; std::vector<int> G,I; const float D=0.22f,CS=0.04f; const int X=24,Y=52,Z=20; std::vector<int> cell[X*Y*Z];
static int cx(float v,float o,int k){int i=(int)floorf((v-o)/CS);return std::max(0,std::min(k-1,i));}
static bool ok(int a,int b){return a==b||a==0&&b>=3||b==0&&a>=3;}
static float hit(V o,V d,int g,std::vector<int>&st,int id){float best=D;
 for(float t=0;t<D+CS;t+=CS*0.5f){V p=o+d*t;int c=cx(p.x,-.48f,X)*Y*Z+cx(p.y,-.05f,Y)*Z+cx(p.z,-.35f,Z);
  for(int f:cell[c]){if(st[f]==id)continue;st[f]=id;int*a=&I[f*3];if(!ok(g,G[a[0]]))continue;V e1=P[a[1]]-P[a[0]],e2=P[a[2]]-P[a[0]],h=cr(d,e2);float q=dot(e1,h);if(fabsf(q)<1e-12f)continue;q=1/q;V s=o-P[a[0]];float u=q*dot(s,h);if(u<0||u>1)continue;V k=cr(s,e1);float v=q*dot(d,k);if(v<0||u+v>1)continue;float r=q*dot(e2,k);if(r>1e-4f&&r<best)best=r;}
  if(best<t)break;}
 return best;}
int main(int c,char**v){FILE*f=fopen(v[1],"rb");int h[2];fread(h,4,2,f);n=h[0];m=h[1];P.resize(n);N.resize(n);G.resize(n);I.resize(m*3);fread(P.data(),12,n,f);fread(N.data(),12,n,f);fread(G.data(),4,n,f);fread(I.data(),4,m*3,f);fclose(f);
 for(int t=0;t<m;t++){V a=P[I[t*3]],b=P[I[t*3+1]],e=P[I[t*3+2]];for(int i=cx(std::min({a.x,b.x,e.x}),-.48f,X);i<=cx(std::max({a.x,b.x,e.x}),-.48f,X);i++)for(int j=cx(std::min({a.y,b.y,e.y}),-.05f,Y);j<=cx(std::max({a.y,b.y,e.y}),-.05f,Y);j++)for(int k=cx(std::min({a.z,b.z,e.z}),-.35f,Z);k<=cx(std::max({a.z,b.z,e.z}),-.35f,Z);k++)cell[i*Y*Z+j*Z+k].push_back(t);}
 const int S=48;std::mt19937 r(1);std::uniform_real_distribution<float>U(0,1);std::vector<V> ds;for(int i=0;i<S;i++){float a=(i+.5f)/S,b=6.2831853f*fmodf(i*0.61803399f,1);float q=sqrtf(a);ds.push_back({q*cosf(b),q*sinf(b),sqrtf(1-a)});}
 std::vector<float> A(n);std::vector<int> st(m,-1);int id=0;
 for(int i=0;i<n;i++){V w=nz(N[i]),t=nz(fabsf(w.y)<.9f?cr({0,1,0},w):cr({1,0,0},w)),b=cr(w,t);float s=0;V o=P[i]+w*0.003f;for(auto&d:ds){V q=t*d.x+b*d.y+w*d.z;float k=hit(o,q,G[i],st,id++);s+=k/D;}A[i]=s/S;}
 f=fopen(v[2],"wb");fwrite(A.data(),4,n,f);fclose(f);}
