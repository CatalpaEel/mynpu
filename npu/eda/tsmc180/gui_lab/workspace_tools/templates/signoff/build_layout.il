; For a fresh exact import of the recorded 20261110 RF1R1W 1950um GDS only.
; Uses local OA copies; must not run on shared PDK libraries.
; Run from the recorded signoff workspace with mynpu_ring2000 available.
ok=errset(progn(
src=dbOpenCellViewByType("mynpu_ring2000" "tsmc_c018_sealring_1p6m" "layout" "" "r")
unless(src error("Source ring missing"))
ring=dbCopyCellView(src "mynpu_lab5_exact" "sealring_1950" "layout" nil nil t)
unless(ring error("Ring copy failed"))
unless(ring~>bBox==list(list(-15.0 -15.0) list(1875.0 2005.0)) error("Unexpected source ring dimensions"))
dx=90.0
dy=-40.0
foreach(i ring~>instances
 x=xCoord(i~>xy)
 y=yCoord(i~>xy)
 cond(
 (i~>cellName=="tsmc_c018_sealring_corner_1p6m"
  i~>xy=list(x+if(x>0 dx 0.0) y+if(y>0 dy 0.0)))
 (i~>cellName=="tsmc_c018_seal_ring_edge_1p6m"
  if(member(i~>orient list("R0" "MX")) then
    i~>xy=list(x y+if(y>0 dy 0.0))
  else
    i~>xy=list(x+if(x>0 dx 0.0) y)
  ))
 (t error("Unexpected ring master: %s" i~>cellName))
 )
)
foreach(s ring~>shapes
 when(s~>lpp==list("prBoundary" "drawing") s~>bBox=list(list(0.0 0.0) list(1950.0 1950.0)))
)
edge=dbOpenCellViewByType("mynpu_ring2000" "tsmc_c018_seal_ring_edge_1p6m" "layout" "" "r")
for(x 1865 1954
 dbCreateInst(ring edge sprintf(nil "added_bottom_%d" x) list(x 0.0) "MX")
 dbCreateInst(ring edge sprintf(nil "added_top_%d" x) list(x 1950.0) "R0")
)
; Remove the 40 excess vertical edge units on each side; do not scale cells.
foreach(i ring~>instances
 when(i~>cellName=="tsmc_c018_seal_ring_edge_1p6m" &&
      member(i~>orient list("R90" "MXR90")) && yCoord(i~>xy)>=1955.0
   dbDeleteObject(i)
 )
)
unless(length(ring~>instances)==7844 error("Unexpected adapted ring count"))
dbSave(ring)
cv=dbOpenCellViewByType("mynpu_lab5_exact" "mynpu_asic_top" "layout" "" "a")
unless(cv error("Top missing"))
dbCreateInst(cv ring "i_sealring" list(0.0 0.0) "R0")
pads=setof(i cv~>instances i~>cellName=="PVDD2CDG" && i~>orient=="R0" && yCoord(i~>xy)==0.0)
unless(pads error("Bottom VDDIO pad not found"))
pad=car(pads)
anchor=dbTransformPoint(list(30.0 113.215) pad~>transform)
dbCreateLabel(cv list("METAL3" "pin") anchor "POC" "centerCenter" "R0" "stick" 1.0)
; GDS 255/9 is RES200 in the Calibre deck. The OA mapping is LUPWDMY/dummy4.
; Follow the input resistor through the imported hierarchy so pad rotations and
; translations are taken from this run. Only the local chip top is annotated.
signalPads=setof(i cv~>instances i~>cellName=="PDDW0204CDG")
unless(length(signalPads)==9 error("Expected nine PDDW0204CDG instances"))
preDrivers=setof(i car(signalPads)~>master~>instances i~>cellName=="B776_PREDRV")
unless(length(preDrivers)==1 error("Unexpected PDDW0204CDG pre-driver hierarchy"))
preDriver=car(preDrivers)
resistors=setof(i preDriver~>master~>instances i~>cellName=="B776_PDRV_RES_1")
unless(length(resistors)==1 error("Cannot uniquely identify PAD series resistor R89"))
resistor=car(resistors)
bodies=setof(s resistor~>master~>shapes s~>lpp==list("RPDUMMY" "drawing"))
unless(length(bodies)==1 error("Expected a single R89 recognition rectangle"))
body=car(bodies)
unless(body~>bBox==list(list(0.0 1.01) list(2.34 2.53)) error("Unexpected R89 geometry"))
predBox=dbTransformBBox(body~>bBox resistor~>transform)
padBox=dbTransformBBox(predBox preDriver~>transform)
foreach(i signalPads
  unless(dbCreateRect(cv list("LUPWDMY" "dummy4") dbTransformBBox(padBox i~>transform))
    error("Could not create PAD resistor marker for %s" i~>name))
)
f=outfile("../outputs/sealring_poc.txt")
fprintf(f "ring_bbox=%L instances=%d\n" ring~>bBox length(ring~>instances))
fprintf(f "pad=%s origin=%L orient=%s POC=%L\n" pad~>name pad~>xy pad~>orient anchor)
fprintf(f "top_bbox=%L dbu=%L\n" cv~>bBox cv~>DBUPerUU)
close(f)
dbSave(cv)
dbClose(cv)
dbClose(ring)
dbClose(src)
cv=dbOpenCellViewByType("mynpu_lab5_exact" "B776_POSTVDD2CDG" "layout" "" "a")
shapes=setof(s cv~>shapes s~>layerName=="PIMP" && s~>bBox==list(list(-2.3 52.91) list(52.3 73.795)))
unless(length(shapes)==1 error("Unexpected PIMP patch geometry; inspect the actual IO library"))
car(shapes)~>bBox=list(list(-2.3 52.91) list(52.59 73.795))
dbSave(cv)
dbClose(cv)
printf("LAB5_BUILD_1950_LAYOUT_PASS\n")

) t)
if(ok then exit(0) else exit(1))
