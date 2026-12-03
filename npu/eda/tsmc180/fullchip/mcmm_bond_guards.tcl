set affected {}
set bonds [dbGet top.insts.cell.name PAD60LU_OBV -p2]
if {[llength $bonds]!=37} {error "Unexpected number of bond PADs"}
set index 0
foreach inst $bonds {
 set orientation [dbGet $inst.orient]
 lassign [lindex [dbGet $inst.box] 0] ix0 iy0 ix1 iy1
 foreach {layer x0 y0 x1 y1} {METAL5 3.3 0.0 56.7 71.36 METAL6 1.5 0.0 58.5 73.16} {
  set xs {};set ys {}
  foreach {x y} [list $x0 $y0 $x0 $y1 $x1 $y0 $x1 $y1] {
   switch $orientation {
    R0 {set xx $x;set yy $y}
    R180 {set xx [expr {60.0-$x}];set yy [expr {73.16-$y}]}
    R90 {set xx [expr {73.16-$y}];set yy $x}
    R270 {set xx $y;set yy [expr {60.0-$x}]}
    default {error "Unexpected bond orientation $orientation"}
   }
   lappend xs [expr {$ix0+$xx}];lappend ys [expr {$iy0+$yy}]
  }
  set xs [lsort -real $xs];set ys [lsort -real $ys]
  set box [list [expr {max(0.0,[lindex $xs 0]-2.5)}] [expr {max(0.0,[lindex $ys 0]-2.5)}] [expr {min(1950.0,[lindex $xs end]+2.5)}] [expr {min(1950.0,[lindex $ys end]+2.5)}]]
  puts "WB_GUARD [dbGet $inst.name] $layer box=$box"
  createRouteBlk -name WB_BOND_GUARD_$index -layer $layer -exceptpgnet -box $box
  incr index
  foreach wire [dbQuery -area $box -objType wire] {
   if {[dbGet $wire.layer.name] eq $layer} {lappend affected [lindex [dbGet $wire.net.name] 0]}
  }
 }
}

puts MCMM_BOND_GUARDS_CREATED

# Calibre M2.S.2: top PVSS2CDG has a wide M2 rail starting at its inner edge.
# LEF does not capture the complete GDS wide-metal spacing influence.
# Keep signal vias 0.8um below this rail; PG was already built in stage02.
set wide_pad [lindex [dbGet top.insts.name i_pad_top_vssio -p] 0]
if {$wide_pad ne "0x0" && $wide_pad ne ""} {
    if {[lindex [dbGet $wide_pad.cell.name] 0] eq "PVSS2CDG" && [lindex [dbGet $wide_pad.orient] 0] in {R180 S}} {
        set wb [dbGet $wide_pad.box]
        if {[llength $wb] == 1} {set wb [lindex $wb 0]}
        lassign $wb wx0 wy0 wx1 wy1
        createRouteBlk -name MCMM_IO_M2_WIDE_GUARD -layer METAL2 -box [list $wx0 [expr {$wy0-0.8}] $wx1 $wy0]
    } else {puts "MCMM_IO_M2_GUARD_REVIEW: unexpected top VSSIO cell/orientation"}
}
