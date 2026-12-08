import sys,math,json
from functools import lru_cache
from sealring_audit_gds import read_gds,flatten
cells,scale,missing=read_gds(sys.argv[1])
top='mynpu_asic_top_postDummy'
ring='sealring_1950'
print([(n,e) for n,es in cells.items() for e in es if e.get('ref')==ring],flush=True)
@lru_cache(None)
def bounds(n):
 out={}
 def add(l,a,b,c,d):
  old=out.get(l)
  out[l]=(min(old[0],a),min(old[1],b),max(old[2],c),max(old[3],d)) if old else (a,b,c,d)
 for e in cells[n]:
  if 'ref' in e:
   if e['ref']==ring:continue
   assert e['angle']%90==0 and e['mag']==1
   angle=math.radians(e['angle']); co=round(math.cos(angle)); si=round(math.sin(angle)); sign=-1 if e['mirror'] else 1
   ox,oy=e['xy'][0]; xx=[ox]; yy=[oy]
   if 'array' in e:
    nx,ny=e['array']; a,b=e['xy'][1]; c,d=e['xy'][2]
    xx=[ox+i*(a-ox)/nx+j*(c-ox)/ny for i in (0,nx-1) for j in (0,ny-1)]
    yy=[oy+i*(b-oy)/nx+j*(d-oy)/ny for i in (0,nx-1) for j in (0,ny-1)]
   for l,(a,b,c,d) in bounds(e['ref']).items():
    xs=[co*x-si*sign*y for x in (a,c) for y in (b,d)]; ys=[si*x+co*sign*y for x in (a,c) for y in (b,d)]
    add(l,min(xs)+min(xx),min(ys)+min(yy),max(xs)+max(xx),max(ys)+max(yy))
  elif e['kind'] in (8,9):
   xs,ys=zip(*e['xy']); m=e.get('width',0)/2+e.get('extension',0)
   add(e['layer'],min(xs)-m,min(ys)-m,max(xs)+m,max(ys)+m)
 return out
b=bounds(top)
print("Excluded layer internal bounds in um", {k:[round(x*scale,6) for x in b[k]] for k in (0,59,62,126) if k in b})
for layers in [set(b)|set(bounds(ring)),set(range(256))-{0,62,126,59}]:
 bb=[f(v[i] for k,v in b.items() if k in layers) for i,f in enumerate([min,min,max,max])]
 dist=float('inf')
 for e in flatten(cells,ring,layers):
  if e['kind'] not in (8,9):continue
  xs,ys=zip(*e['xy']);m=e.get('width',0)/2+e.get('extension',0)
  dist=min(dist,math.hypot(max(min(xs)-m-bb[2],bb[0]-max(xs)-m,0),max(min(ys)-m-bb[3],bb[1]-max(ys)-m,0)))
 print('layers',sorted(layers&(set(b)|set(bounds(ring)))),'bbox',[i*scale for i in bb],'lower_bound_um',dist*scale)
