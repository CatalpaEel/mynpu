# mynpu 原 core 边界布局布线实录

本次复用上轮 SS 综合的映射网表，系统时钟 20 ns，JTAG 时钟 100 ns。新运行的 floorplan_geometry.rpt 实测 die 为 1950 × 1950 µm，core 为 {130.48 129.36 1819.84 1819.84}。两块 SRAM 的左下角分别为 (130.48, 129.36) 和 (130.48, 1095.99) µm。此前紧凑版的四角裕量属于另一份版图。

下文按 Innovus 的八个执行阶段记录。每张图均由该阶段保存的数据库重新打开后执行 `fit`、`redraw` 和 `dumpToGIF` 采集。代码摘自本次实际执行的 Tcl 快照。展开可查看完整命令与参数。运行目录为 `eda-runs/20261126-mcmm-reference-core`。

## 01　Floorplan、两块 SRAM 与 PAD 环

floorPlan 使用显式坐标固定核心区。placeInstance 固定两块 SRAM，addHaloToBlock 给宏边缘留出间距。图中检查两块宏都在左边，上下相对的信号端留有通道。PAD 和 bond window 沿四边放置。核对实际坐标应看 floorplan_geometry.rpt。

```tcl
floorPlan -site core7T -b [concat {0 0 1950 1950 0 0 1950 1950} $core_box] -noSnapToGrid
    placeInstance $name $x $y $orientation -fixed
    addHaloToBlock $left $bottom $right $top $name -snapToSite
```

![Floorplan、两块 SRAM 与 PAD 环，Innovus 检查点 03_io_floorplan](images/mcmm-reference-core/03_io_floorplan.gif)

<details><summary>本阶段完整 Tcl</summary>

```tcl
# Adapted to the current mynpu design from the Lab 4 procedure.
# Fixed 1950um die; nine signal pads; two SRAM macros; single TT analysis.
set run_root [file normalize [file join [file dirname [info script]] ..]]
set out $run_root/mynpu/pnr
file mkdir $out/checkpoints $out/reports $out/outputs
source $run_root/scripts/flow_paths.tcl
set stdroot $pdk/tcb018gbwp7t_290a/TSMCHOME/digital
setMultiCpuUsage -localCpu 8
set init_verilog $run_root/mynpu/chip_synth/mynpu_asic_top.postsyn.v
set init_top_cell mynpu_asic_top
set init_lef_file [list $stdroot/Back_End/lef/tcb018gbwp7t_270a/lef/tcb018gbwp7t_6lm.lef $pdk/tpd018nv_280a/TSMCHOME/digital/Back_End/lef/tpd018nv_280a/mt_2/6lm/lef/tpd018nv_6lm.lef $pdk/tpd018nv_280a/TSMCHOME/digital/Back_End/lef/tpd018nv_280a/mt_2/6lm/lef/antenna_6lm.lef $pdk/tpb018v_180a/TSMCHOME/digital/Back_End/lef/tpb018v_180a/cup/6lm/lef/tpb018v_6lm.lef $macro/RA1SHD_2048x32M8.vclef $macro/RA1SHD_2048x32M8_ant.lef]
set init_mmmc_file $run_root/scripts/chip_mmmc.tcl
set init_pwr_net VDD
set init_gnd_net VSS
setLibraryUnit -cap 1pf -time 1ns
init_design
setDesignMode -process 180 -bottomRoutingLayer METAL2 -topRoutingLayer METAL6
setAnalysisMode -analysisType onChipVariation -cppr both
setDelayCalMode -SIAware false
puts FLOW_STAGE_OK_CHIP_IMPORT
# Default to the reference 130um-margin floorplan. Compact ring is an experiment.
set core_box {130.48 129.36 1819.84 1819.84}
if {[info exists env(CHIP_COMPACT_CORE)] && $env(CHIP_COMPACT_CORE) eq "1"} {set core_box {122.08 121.52 1827.68 1827.68}}
floorPlan -site core7T -b [concat {0 0 1950 1950 0 0 1950 1950} $core_box] -noSnapToGrid
lassign $core_box lx by rx ty
set macronames [lsort [dbGet [dbGet top.insts.cell.name RA1SHD_2048x32M8 -p2].name]]
if {[llength $macronames] != 2} {error "Expected two SRAM macros; got $macronames"}
# Respect the full macro outline: native OVERLAP is inset by 5.2um.
# 12um at the signal edge leaves about 6.8um outside the outline; other
# halos of 5.2um reserve the outline without wasting an extra outer channel.
set macro_plan [list [list [lindex $macronames 0] $lx $by R180 5.2 5.2 5.2 12] [list [lindex $macronames 1] $lx [expr {$ty-723.85}] R0 5.2 12 5.2 5.2]]
if {[info exists env(CHIP_MACRO_PLAN)] && $env(CHIP_MACRO_PLAN) eq "diagonal"} {
    set macro_plan [list [list [lindex $macronames 0] $lx $by R90 5.2 5.2 12 5.2] [list [lindex $macronames 1] [expr {$rx-723.85}] [expr {$ty-554.595}] R270 12 5.2 5.2 5.2]]
}
foreach row $macro_plan {
    lassign $row name x y orientation left bottom right top
    placeInstance $name $x $y $orientation -fixed
    addHaloToBlock $left $bottom $right $top $name -snapToSite
}
# Remove rows against the full macro outline, not the inset OVERLAP.
# Leave 0.50um M1 clearance; do not block legal macro signal pin access.
foreach name $macronames {
 set box [lindex [dbGet [dbGet top.insts.name $name -p].box] 0]
 lassign $box mx0 my0 mx1 my1
 cutRow -area [list [expr {$mx0-0.50}] [expr {$my0-0.50}] [expr {$mx1+0.50}] [expr {$my1+0.50}]]
}
set geometry [open $out/reports/floorplan_geometry.rpt w]
puts $geometry "die [dbGet top.fPlan.box]"
puts $geometry "core [dbGet top.fPlan.coreBox]"
foreach name $macronames {
    set ip [dbGet top.insts.name $name -p]
    puts $geometry "$name box=[dbGet $ip.box] halo=[dbGet $ip.pHaloBox]"
}
close $geometry
checkFPlan -reportUtil -outFile $out/reports/floorplan_check.rpt
saveDesign $out/checkpoints/01_core_floorplan.enc
puts FLOW_STAGE_OK_CHIP_FLOORPLAN
foreach {name x y ori} {corner_bl 0 0 R0 corner_br 1835 0 MY corner_tl 0 1835 MX corner_tr 1835 1835 R180} {
    addInst -cell PCORNER -inst $name -loc [list $x $y] -ori $ori -place_status fixed -dontSnapToPlacementGrid
}
# port, side, tangential coordinate, direction
set signal_plan {
    clk_i top 1600 in rst_ni left 1600 in tck_i left 850 in tms_i left 950 in td_i left 1050 in td_o left 1150 out boot_ready_i bottom 460 in npu_irq_o bottom 1600 out cpu_debug_halted_o right 460 out
}
array set side_ori {top R180 bottom R0 left R270 right R90}
set pad_plan {}
foreach {port side pos direction} $signal_plan {
    if {$side in {top bottom}} {
        set x $pos; set y [expr {$side eq "top" ? 1835 : 0}]
    } else {
        set x [expr {$side eq "right" ? 1835 : 0}]; set y $pos
    }
    set name i_pad_$port
    addInst -cell PDDW0204CDG -inst $name -loc [list $x $y] -ori $side_ori($side) -place_status fixed -dontSnapToPlacementGrid
    # Preserve the core net through a hierarchical terminal while port aliases
    # are normalized by detachModulePort/attachModulePort.
    set core_term [dbGet top.hInst.hInsts.hInstTerms.name i_soc/$port -p]
    if {$core_term eq "0x0" || $core_term eq ""} {
        set original_net [dbGet [dbGet top.terms.name $port -p].net]
        set core_term [lindex [dbGet $original_net.instTerms] 0]
    }
    if {$core_term eq "0x0" || $core_term eq ""} {error "Missing core connection for $port"}
    addNet ${port}_pad
    detachModulePort - $port
    attachModulePort - $port ${port}_pad
    set core_net [dbGet $core_term.net.name]
    set ext_net [dbGet [dbGet top.terms.name $port -p].net.name]
    if {$core_net eq $ext_net || $core_net eq "0x0" || $core_net eq ""} {error "Invalid pad connection $port"}
    attachTerm $name PAD $ext_net
    if {$direction eq "in"} {
        attachTerm $name C $core_net
        attachTerm $name OEN 1'b1
        attachTerm $name IE 1'b1
        attachTerm $name I 1'b0
    } else {
        attachTerm $name I $core_net
        attachTerm $name OEN 1'b0
        attachTerm $name IE 1'b0
    }
    attachTerm $name PE 1'b0
    attachTerm $name DS 1'b0
    lappend pad_plan [list $name PDDW0204CDG $side $pos]
}
set supply_terms {}
foreach side {top bottom left right} {
    foreach {suffix cell pos} {vdd_1 PVDD1CDG 260 vss_1 PVSS1CDG 360 vdd_2 PVDD1CDG 650 vss_2 PVSS1CDG 750 vddio PVDD2CDG 1250 vssio PVSS2CDG 1350 poc PVDD2POC 1450} {
        if {$side in {top bottom}} {
            set x $pos; set y [expr {$side eq "top" ? 1835 : 0}]
        } else {
            set x [expr {$side eq "right" ? 1835 : 0}]; set y $pos
        }
        set name i_pad_${side}_$suffix
        addInst -cell $cell -inst $name -loc [list $x $y] -ori $side_ori($side) -place_status fixed -dontSnapToPlacementGrid
        lappend pad_plan [list $name $cell $side $pos]
        if {$suffix in {vddio poc}} {lappend supply_terms [list $name VDDPST]}
        if {$suffix eq "vssio"} {lappend supply_terms [list $name VSSPST]}
    }
}
# Register actual IO sides before filling. Preserve all fixed geometry.
set io_file [open $out/outputs/io_registration.io w]
puts $io_file "(globals\n version = 3\n io_order = default\n)\n(iopad"
foreach {side corner ori} {topright corner_tr R180 topleft corner_tl MX bottomleft corner_bl R0 bottomright corner_br MY} {
    puts $io_file [format { (%s (inst name="%s" cell="PCORNER" orientation=%s place_status=fixed))} $side $corner $ori]
}
set before [dict create]
foreach row $pad_plan {
    set ip [dbGet top.insts.name [lindex $row 0] -p]
    dict set before [lindex $row 0] [list [dbGet $ip.box] [dbGet $ip.orient]]
}
foreach side {top bottom left right} {
    puts $io_file " ($side"
    foreach row [lsort -real -index 3 $pad_plan] {
        lassign $row name cell row_side pos
        if {$row_side ne $side} {continue}
        puts $io_file [format {  (inst name="%s" cell="%s" offset=%.6f indent=0 orientation=%s place_status=fixed)} $name $cell $pos $side_ori($side)]
    }
    puts $io_file " )"
}
puts $io_file ")"
close $io_file
saveDesign $out/checkpoints/02_pre_io_registration.enc
loadIoFile $out/outputs/io_registration.io -noAdjustDieSize -specifiedIosOnly
dict for {name prior} $before {
    set ip [dbGet top.insts.name $name -p]
    if {[dbGet $ip.box] ne [lindex $prior 0] || [dbGet $ip.orient] ne [lindex $prior 1]} {error "IO registration moved $name"}
}
foreach row $pad_plan {
    lassign $row name cell side pos
    if {$side in {top bottom}} {
        set x $pos; set y [expr {$side eq "top" ? 1876.84 : 0}]
    } else {
        set x [expr {$side eq "right" ? 1876.84 : 0}]; set y $pos
    }
    addInst -physical -cell PAD60LU_OBV -inst bond_$name -loc [list $x $y] -ori $side_ori($side) -place_status fixed -dontSnapToPlacementGrid
}
addNet VDDPST -power
addNet VSSPST -ground
globalNetConnect VDD -type pgpin -pin VDD -all
globalNetConnect VSS -type pgpin -pin VSS -all
foreach row $supply_terms {lassign $row name pin; attachTerm $name $pin $pin}
set ex [open $out/outputs/tie_supply_exclude.txt w]
foreach row $supply_terms {lassign $row name pin; puts $ex $name/$pin}
close $ex
foreach side {top bottom left right} {
    addIoFiller -cell {PFILLER20 PFILLER10 PFILLER5 PFILLER1 PFILLER05 PFILLER0005} -prefix IOF_$side -side $side -fillerOrient $side_ori($side)
}
# External signal labels are placed inside the corresponding bond windows.
foreach {port side pos direction} $signal_plan {
    if {$side in {top bottom}} {
        set x [expr {$pos+10}]; set y [expr {$side eq "top" ? 1948 : 1}]
    } else {
        set x [expr {$side eq "right" ? 1948 : 1}]; set y [expr {$pos+10}]
    }
    set net [dbGet [dbGet top.terms.name $port -p].net.name]
    createPhysicalPin $port -net $net -layer METAL4 -rect [list $x $y [expr {$x+1}] [expr {$y+1}]]
}
createPGPin VDD -net VDD -geom METAL4 270 1948 280 1949
createPGPin VSS -net VSS -geom METAL4 370 1948 380 1949
createPGPin VDDPST -net VDDPST -geom METAL4 1260 1948 1270 1949
createPGPin VSSPST -net VSSPST -geom METAL4 1360 1948 1370 1949
saveNetlist $out/outputs/03_io_connected.v -phys
defOut $out/outputs/03_io_floorplan.def
saveIoFile -locations -includeCellName $out/outputs/io_registered.io
saveDesign $out/checkpoints/03_io_floorplan.enc
puts FLOW_STAGE_OK_CHIP_IO_FLOORPLAN
exit
```

</details>

## 02　电源环、条带和 SRAM 电源

addRing 在 core 外建立 VDD/VSS 环。addStripe 跨核心区分配电源，sroute 把 PAD、SRAM 与标准单元行接上。图中可观察金属网格，是否真正接通要看 verifyConnectivity。

```tcl
addRing -nets {VDD VSS} -type core_rings -follow core -layer {top METAL5 bottom METAL5 left METAL4 right METAL4} -width $ring_width -spacing $ring_spacing -offset $ring_offset -center 0
sroute -nets {VDD VSS} -connect {blockPin} -inst $macronames -blockPin useLef -blockPinWidthRange {0.001 1000} -blockPinLayerRange {METAL3 METAL4} -blockPinTarget {ring stripe} -layerChangeRange {METAL3 METAL5} -allowLayerChange 1 -allowJogging 1 -targetViaLayerRange {METAL3 METAL5} -crossoverViaLayerRange {METAL3 METAL5}
sroute -nets {VDD VSS} -connect {padPin} -area {80 80 1920 1920} -connectInsideArea -padPinTarget {ring} -padPinPortConnect {allPort allGeom} -padPinLayerRange {METAL2 METAL2} -layerChangeRange {METAL2 METAL5} -allowLayerChange 1 -allowJogging 1 -targetViaLayerRange {METAL2 METAL5} -crossoverViaLayerRange {METAL2 METAL5} -detailed_log
sroute -nets {VDD VSS} -connect {corePin} -corePinLayer {METAL1} -corePinTarget {firstAfterRowEnd} -layerChangeRange {METAL1 METAL4} -allowLayerChange 1 -allowJogging 0 -targetViaLayerRange {METAL1 METAL4} -crossoverViaLayerRange {METAL1 METAL4}
addWellTap -cell TAPCELLBWP7T -cellInterval 60 -checkerBoard -prefix WELLTAP
```

![电源环、条带和 SRAM 电源，Innovus 检查点 06_powerplan](images/mcmm-reference-core/06_powerplan.gif)

<details><summary>本阶段完整 Tcl</summary>

```tcl
set run_root [file normalize [file join [file dirname [info script]] ..]]
set out $run_root/mynpu/pnr
restoreDesign $out/checkpoints/03_io_floorplan.enc.dat mynpu_asic_top
setMultiCpuUsage -localCpu 8
setDesignMode -process 180 -bottomRoutingLayer METAL2 -topRoutingLayer METAL6
set macronames [lsort [dbGet [dbGet top.insts.cell.name RA1SHD_2048x32M8 -p2].name]]
if {[llength $macronames] != 2} {error "Expected two SRAMs"}
globalNetConnect VDD -type pgpin -pin VDD -all
globalNetConnect VSS -type pgpin -pin VSS -all
setAddRingMode -reset
setAddRingMode -avoid_short true -stacked_via_bottom_layer METAL1 -stacked_via_top_layer METAL5
set ring_width 4
set ring_spacing 2
set ring_offset 2
if {[info exists env(CHIP_COMPACT_CORE)] && $env(CHIP_COMPACT_CORE) eq "1"} {set ring_width 2;set ring_spacing 1;set ring_offset 1}
addRing -nets {VDD VSS} -type core_rings -follow core -layer {top METAL5 bottom METAL5 left METAL4 right METAL4} -width $ring_width -spacing $ring_spacing -offset $ring_offset -center 0
# Corner macros use the core rings and over-macro grid directly.
# An extra all-around block ring would collide with the adjacent core ring.
deselectAll
verify_drc -check_only special -report $out/reports/04_rings_drc.rpt
saveDesign $out/checkpoints/04_rings.enc
puts FLOW_STAGE_OK_CHIP_PG_RINGS
setAddStripeMode -reset
setAddStripeMode -break_at {block_ring outer_ring} -allow_jog none -stacked_via_bottom_layer METAL4 -stacked_via_top_layer METAL5 -orthogonal_only false
addStripe -nets {VDD VSS} -layer METAL4 -direction vertical -width 2 -spacing 1 -set_to_set_distance 40 -start_from left -start_offset 8 -block_ring_bottom_layer_limit METAL4 -block_ring_top_layer_limit METAL5 -padcore_ring_bottom_layer_limit METAL4 -padcore_ring_top_layer_limit METAL5
addStripe -nets {VDD VSS} -layer METAL5 -direction horizontal -width 4 -spacing 2 -set_to_set_distance 60 -start_from top -start_offset 1 -block_ring_bottom_layer_limit METAL4 -block_ring_top_layer_limit METAL5 -padcore_ring_bottom_layer_limit METAL4 -padcore_ring_top_layer_limit METAL5
setSrouteMode -blockPinConnectRingPinCorners true
sroute -nets {VDD VSS} -connect {blockPin} -inst $macronames -blockPin useLef -blockPinWidthRange {0.001 1000} -blockPinLayerRange {METAL3 METAL4} -blockPinTarget {ring stripe} -layerChangeRange {METAL3 METAL5} -allowLayerChange 1 -allowJogging 1 -targetViaLayerRange {METAL3 METAL5} -crossoverViaLayerRange {METAL3 METAL5}
foreach name $macronames {
    lassign [lindex [dbGet [dbGet top.insts.name $name -p].box] 0] x0 y0 x1 y1
    setAddStripeMode -reset
    setAddStripeMode -break_at none -allow_jog none -stacked_via_bottom_layer METAL4 -stacked_via_top_layer METAL6 -orthogonal_only false -remove_floating_stripe_over_block false
    addStripe -nets {VDD} -layer METAL6 -direction vertical -width 4 -spacing 4 -set_to_set_distance 40 -start_from left -start_offset 14 -area [list $x0 [expr {$y0-14}] $x1 [expr {$y1+14}]] -block_ring_bottom_layer_limit METAL4 -block_ring_top_layer_limit METAL5 -padcore_ring_bottom_layer_limit METAL4 -padcore_ring_top_layer_limit METAL5
    addStripe -nets {VSS} -layer METAL6 -direction vertical -width 4 -spacing 4 -set_to_set_distance 40 -start_from left -start_offset 22 -area [list $x0 [expr {$y0-20}] $x1 [expr {$y1+20}]] -block_ring_bottom_layer_limit METAL4 -block_ring_top_layer_limit METAL5 -padcore_ring_bottom_layer_limit METAL4 -padcore_ring_top_layer_limit METAL5
    setAddStripeMode -reset
    setAddStripeMode -break_at none -allow_jog none -stacked_via_bottom_layer METAL3 -stacked_via_top_layer METAL6 -orthogonal_only false -split_vias true -remove_floating_stripe_over_block false
    addStripe -nets {VDD VSS} -layer METAL5 -direction horizontal -width 4 -spacing 2 -set_to_set_distance 30 -start_from top -start_offset 15.68 -area [list [expr {$x0-20}] [expr {$y0+10}] [expr {$x1+20}] [expr {$y1-8.85}]] -block_ring_bottom_layer_limit METAL4 -block_ring_top_layer_limit METAL5 -padcore_ring_bottom_layer_limit METAL4 -padcore_ring_top_layer_limit METAL5
}
verify_drc -check_only special -report $out/reports/05_sram_power_drc.rpt
defOut -routing $out/outputs/05_sram_power.def
saveDesign $out/checkpoints/05_sram_power.enc
puts FLOW_STAGE_OK_CHIP_SRAM_POWER
setSrouteMode -reset
setSrouteMode -padPinSplit {10 0.6}
sroute -nets {VDD VSS} -connect {padPin} -area {80 80 1920 1920} -connectInsideArea -padPinTarget {ring} -padPinPortConnect {allPort allGeom} -padPinLayerRange {METAL2 METAL2} -layerChangeRange {METAL2 METAL5} -allowLayerChange 1 -allowJogging 1 -targetViaLayerRange {METAL2 METAL5} -crossoverViaLayerRange {METAL2 METAL5} -detailed_log
sroute -nets {VDD VSS} -connect {corePin} -corePinLayer {METAL1} -corePinTarget {firstAfterRowEnd} -layerChangeRange {METAL1 METAL4} -allowLayerChange 1 -allowJogging 0 -targetViaLayerRange {METAL1 METAL4} -crossoverViaLayerRange {METAL1 METAL4}
addWellTap -cell TAPCELLBWP7T -cellInterval 60 -checkerBoard -prefix WELLTAP
verifyWellTap -cell TAPCELLBWP7T -rule 30 -report $out/reports/06_welltap.rpt
# Dense decap prefill is optional and omitted here to leave legal cell sites.
# Well taps and their rule-30 check remain above.
globalNetConnect VDD -type pgpin -pin VDD -all
globalNetConnect VSS -type pgpin -pin VSS -all
source $run_root/scripts/fix_pg_edge_vias.tcl
verify_drc -check_only special -report $out/reports/06_powerplan_drc.rpt
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/06_core_pg.rpt
verifyConnectivity -type special -net {VDDPST VSSPST} -allPGPinPort -error 100000 -report $out/reports/06_io_pg.rpt
defOut -routing $out/outputs/06_powerplan.def
saveDesign $out/checkpoints/06_powerplan.enc
puts FLOW_STAGE_OK_CHIP_POWERPLAN
exit
```

</details>

## 03　标准单元布局与局部预留

place_opt_design 根据四角约束摆放标准单元。高密度端点周边预留 site，两块 SRAM 之间另设部分密度限制。图中可区分固定宏和已放置的标准单元。实际密度见布局报告。

```tcl
setOptMode -maxDensity 0.97 -fixHoldAllowSetupTnsDegrade false -setupTargetSlack 1.0 -setupTargetSlackForReclaim 1.0
setPlaceMode -place_global_max_density 0.94
source $run_root/scripts/reserve_timing_space.tcl
place_opt_design
```

![标准单元布局与局部预留，Innovus 检查点 08_post_tie](images/mcmm-reference-core/08_post_tie.gif)

<details><summary>本阶段完整 Tcl</summary>

```tcl
set run_root [file normalize [file join [file dirname [info script]] ..]]
set out $run_root/mynpu/pnr
restoreDesign $out/checkpoints/06_powerplan.enc.dat mynpu_asic_top
setMultiCpuUsage -localCpu 8
setDesignMode -process 180 -bottomRoutingLayer METAL2 -topRoutingLayer METAL6
setAnalysisMode -analysisType onChipVariation -cppr both
setDelayCalMode -SIAware false
setOptMode -maxDensity 0.97 -fixHoldAllowSetupTnsDegrade false -setupTargetSlack 1.0 -setupTargetSlackForReclaim 1.0
setPlaceMode -place_detail_preroute_as_obs {} -place_detail_use_check_drc true
setPlaceMode -place_global_cong_effort high
# Limit local hot spots; setOptMode -maxDensity only bounds optimization growth.
setPlaceMode -place_global_max_density 0.94
setPlaceMode -place_global_ignore_scan true -place_global_reorder_scan false
source $run_root/scripts/reserve_timing_space.tcl
place_opt_design
checkPlace $out/reports/07_place_check.rpt -ignoreOutOfCore
saveDesign $out/checkpoints/07_placed.enc
puts FLOW_STAGE_OK_CHIP_PLACEMENT_COMMAND_COMPLETED
source $run_root/scripts/optimize_pads.tcl
setTieHiLoMode -cell {TIEHBWP7T TIELBWP7T} -maxFanout 1 -maxDistance 100
addTieHiLo -cellPin {PDDW0204CDG:I PDDW0204CDG:DS PDDW0204CDG:OEN PDDW0204CDG:PE PDDW0204CDG:IE}
setTieHiLoMode -cell {TIEHBWP7T TIELBWP7T} -maxFanout 8 -maxDistance 50
addTieHiLo -keepExisting true -excludePin $out/outputs/tie_supply_exclude.txt
globalNetConnect VDD -type pgpin -pin VDD -all
globalNetConnect VSS -type pgpin -pin VSS -all
refinePlace
checkPlace $out/reports/08_post_tie_place.rpt -ignoreOutOfCore
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/08_post_tie_pg.rpt
timeDesign -preCTS -expandedViews -outDir $out/reports/preCTS
saveNetlist $out/outputs/08_post_tie.v -phys
source $run_root/scripts/mcmm_bond_guards.tcl
saveDesign $out/checkpoints/08_post_tie.enc
puts FLOW_STAGE_OK_CHIP_TIE_PRECTS_COMMANDS_COMPLETED
exit
```

</details>

## 04　时钟树综合

ccopt_design 构建 sys_clk 和 jtag_clk 时钟树。切为传播时钟后，timeDesign 分别检查 setup 和 hold。全芯片视图上变化可能很小，时序变化以 postCTS 报告为准。

```tcl
create_ccopt_clock_tree_spec -views {func_ss_io func_tt_io func_ff0_io func_ffm40_io}
set_ccopt_property target_skew 0.10
ccopt_design
set_propagated_clock [get_clocks {sys_clk jtag_clk}]
timeDesign -postCTS -expandedViews -outDir $out/reports/postCTS
timeDesign -postCTS -hold -expandedViews -outDir $out/reports/postCTS_hold
```

![时钟树综合，Innovus 检查点 10_post_cts](images/mcmm-reference-core/10_post_cts.gif)

<details><summary>本阶段完整 Tcl</summary>

```tcl
set run_root [file normalize [file join [file dirname [info script]] ..]]
set out $run_root/mynpu/pnr
restoreDesign $out/checkpoints/08_post_tie.enc.dat mynpu_asic_top
source $run_root/scripts/fix_pg_edge_vias.tcl
verify_drc -check_only special -report $out/reports/09_pg_edge_cleanup_drc.rpt
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/09_pg_edge_cleanup_connectivity.rpt
setMultiCpuUsage -localCpu 8
setAnalysisMode -analysisType onChipVariation -cppr both
setPlaceMode -place_global_ignore_scan true -place_global_reorder_scan false
set_ccopt_property primary_delay_corner delay_ss_io
set_ccopt_property buffer_cells {CKBD1BWP7T CKBD2BWP7T CKBD4BWP7T CKBD6BWP7T CKBD8BWP7T CKBD10BWP7T CKBD12BWP7T}
set_ccopt_property inverter_cells {INVD1BWP7T INVD2BWP7T INVD4BWP7T INVD8BWP7T INVD12BWP7T}
set_ccopt_property update_io_latency false
set_ccopt_property force_update_io_latency false
create_ccopt_clock_tree_spec -views {func_ss_io func_tt_io func_ff0_io func_ffm40_io}
set_interactive_constraint_modes [all_constraint_modes -active]
set_clock_uncertainty -setup 0.47 [get_clocks {sys_clk jtag_clk}]
set_clock_uncertainty -hold 0.2 [get_clocks {sys_clk jtag_clk}]
set_input_transition 0.5 [get_ports {clk_i tck_i}]
set_interactive_constraint_modes {}
foreach tree {sys_clk jtag_clk} {
    set_ccopt_property source_output_max_trans 0.5 -clock_tree $tree
    set_ccopt_property source_max_capacitance 5.0 -clock_tree $tree
}
set_ccopt_property target_skew 0.10
setOptMode -setupTargetSlack 0.75 -setupTargetSlackForReclaim 0.75 -maxDensity 0.97
ccopt_design -check_prerequisites
saveDesign $out/checkpoints/09_pre_cts.enc
ccopt_design
set_interactive_constraint_modes [all_constraint_modes -active]
set_global timing_io_use_clock_network_latency always
set_propagated_clock [get_clocks {sys_clk jtag_clk}]
set_interactive_constraint_modes {}
globalNetConnect VDD -type pgpin -pin VDD -all
globalNetConnect VSS -type pgpin -pin VSS -all
checkPlace $out/reports/10_cts_place.rpt -ignoreOutOfCore
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/10_cts_pg.rpt
timeDesign -postCTS -expandedViews -outDir $out/reports/postCTS
timeDesign -postCTS -hold -expandedViews -outDir $out/reports/postCTS_hold
saveDesign $out/checkpoints/10_post_cts.enc
puts FLOW_STAGE_OK_CHIP_CTS_COMMANDS_COMPLETED
exit
```

</details>

## 04b　释放局部空间并修复 hold

释放先前的局部预留，让工具在短路径附近插入延迟单元。holdTargetSlack 设置优化目标。核对 holdFix 后的 setup 和 hold 两份报告，观察修短路径对慢角的影响。

```tcl
source $run_root/scripts/release_timing_space.tcl
setOptMode -maxDensity 0.97 -holdTargetSlack 0.20 -fixHoldAllowSetupTnsDegrade false
optDesign -postCTS -hold -expandedViews -outDir $out/reports/postCTS_holdFix
timeDesign -postCTS -expandedViews -outDir $out/reports/postCTS_holdFix_setup_check
timeDesign -postCTS -hold -expandedViews -outDir $out/reports/postCTS_holdFix_hold_check
```

![释放局部空间并修复 hold，Innovus 检查点 11_pre_route](images/mcmm-reference-core/11_pre_route.gif)

<details><summary>本阶段完整 Tcl</summary>

```tcl
set run_root [file normalize [file join [file dirname [info script]] ..]]
set out $run_root/mynpu/pnr
restoreDesign $out/checkpoints/10_post_cts.enc.dat mynpu_asic_top
setMultiCpuUsage -localCpu 8
setAnalysisMode -analysisType onChipVariation -cppr both
setPlaceMode -place_global_ignore_scan true -place_global_reorder_scan false
source $run_root/scripts/release_timing_space.tcl
setOptMode -maxDensity 0.97 -holdTargetSlack 0.20 -fixHoldAllowSetupTnsDegrade false
optDesign -postCTS -hold -expandedViews -outDir $out/reports/postCTS_holdFix
globalNetConnect VDD -type pgpin -pin VDD -all
globalNetConnect VSS -type pgpin -pin VSS -all
checkPlace $out/reports/11_holdfix_place.rpt -ignoreOutOfCore
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/11_holdfix_pg.rpt
timeDesign -postCTS -expandedViews -outDir $out/reports/postCTS_holdFix_setup_check
timeDesign -postCTS -hold -expandedViews -outDir $out/reports/postCTS_holdFix_hold_check
saveDesign $out/checkpoints/11_pre_route.enc
puts FLOW_STAGE_OK_CHIP_CTS_HOLDFIX_COMMANDS_COMPLETED
exit
```

</details>

## 05　详细布线与布线后提取

routeDesign 完成信号布线。布线后用实际线长与过孔重新估算延迟，全芯片视图显示路由覆盖，关键路径请看 postRoute 各角报告。

```tcl
routeDesign
verify_drc -check_only default -limit 100000 -report $out/reports/12_route_drc.rpt
timeDesign -postRoute -expandedViews -outDir $out/reports/postRoute
timeDesign -postRoute -hold -expandedViews -outDir $out/reports/postRoute_hold
```

![详细布线与布线后提取，Innovus 检查点 12_routed](images/mcmm-reference-core/12_routed.gif)

<details><summary>本阶段完整 Tcl</summary>

```tcl
set run_root [file normalize [file join [file dirname [info script]] ..]]
set out $run_root/mynpu/pnr
if {[file exists $out/checkpoints/11_pre_route.enc.dat]} {
    restoreDesign $out/checkpoints/11_pre_route.enc.dat mynpu_asic_top
} else {
    restoreDesign $out/checkpoints/10_post_cts.enc.dat mynpu_asic_top
}
setMultiCpuUsage -localCpu 8
setDesignMode -process 180 -bottomRoutingLayer METAL2 -topRoutingLayer METAL6
setAnalysisMode -analysisType onChipVariation -cppr both
setPlaceMode -place_global_ignore_scan true -place_global_reorder_scan false
# A saved CTS checkpoint can still contain overlaps after a failed refinePlace.
# Check actual legality before starting a costly signal-routing attempt.
checkPlace $out/reports/11_route_entry_place.rpt -ignoreOutOfCore
set placement_file [open $out/reports/11_route_entry_place.rpt r]
set placement_report [read $placement_file]
close $placement_file
if {[regexp {Total instances with placement violations: [1-9]} $placement_report] || ![regexp {Number of Unplaced Instances = 0} $placement_report]} {
    error "Placement is not legal; stop before routing"
}
if {![file exists $out/checkpoints/11_pre_route.enc.dat]} {
    saveDesign $out/checkpoints/11_pre_route.enc
}
# Native IO rails are retained; no duplicate ordinary routing across IO OBS.
setAttribute -net VDDPST -skip_routing true
setAttribute -net VSSPST -skip_routing true
setNanoRouteMode -routeWithTimingDriven true -routeDesignRouteClockNetsFirst true
setNanoRouteMode -drouteFixAntenna true -droutePostRouteSpreadWire false
# This library labels its antenna diode as CORE rather than ANTENNACELL,
# so name it explicitly instead of relying on automatic LEF discovery.
setNanoRouteMode -routeInsertAntennaDiode true -routeAntennaCellName ANTENNABWP7T
# Give congested dataflow nets a bounded search-and-repair attempt rather than
# accepting the router's early stop after its initial detailed-route pass.
setNanoRouteMode -drouteAutoStop false -drouteEndIteration 20
setExtractRCMode -engine postRoute -effortLevel low -tQuantusForPostRoute false
routeDesign
globalNetConnect VDD -type pgpin -pin VDD -all
globalNetConnect VSS -type pgpin -pin VSS -all
saveDesign $out/checkpoints/12_route_raw.enc
verify_drc -check_only default -limit 100000 -report $out/reports/12_route_drc.rpt
verifyConnectivity -type regular -error 100000 -report $out/reports/12_route_signal.rpt
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/12_route_pg.rpt
verifyProcessAntenna -report $out/reports/12_route_antenna.rpt
timeDesign -postRoute -expandedViews -outDir $out/reports/postRoute
timeDesign -postRoute -hold -expandedViews -outDir $out/reports/postRoute_hold
defOut -routing $out/outputs/12_route.def
saveDesign $out/checkpoints/12_routed.enc
puts FLOW_STAGE_OK_CHIP_ROUTE_COMMANDS_COMPLETED
exit
```

</details>

## 06　布线后优化与物理检查

分别优化 setup 和 hold，填入 filler，检查标准单元放置、信号短路、PG 连通性和天线。最终时序须读取各角报告，保存检查点本身不代表验收通过。

```tcl
    optDesign -postRoute -setup -expandedViews -outDir $out/reports/postRoute_setupFix
    optDesign -postRoute -hold -expandedViews -outDir $out/reports/postRoute_holdFix
addFiller
verify_drc -check_only default -limit 100000 -report $out/reports/13_final_drc.rpt
verifyProcessAntenna -report $out/reports/13_final_antenna.rpt
timeDesign -postRoute -expandedViews -outDir $out/reports/final_setup
timeDesign -postRoute -hold -expandedViews -outDir $out/reports/final_hold
```

![布线后优化与物理检查，Innovus 检查点 13_finished](images/mcmm-reference-core/13_finished.gif)

<details><summary>本阶段完整 Tcl</summary>

```tcl
set run_root [file normalize [file join [file dirname [info script]] ..]]
set out $run_root/mynpu/pnr
if {[info exists env(FLOW_RESUME_FINISHED)] && $env(FLOW_RESUME_FINISHED) eq "1"} {
    restoreDesign $out/checkpoints/13_finished.enc.dat mynpu_asic_top
    deleteFiller -prefix FILLER
} else {
    restoreDesign $out/checkpoints/12_routed.enc.dat mynpu_asic_top
}
setMultiCpuUsage -localCpu 8
setDesignMode -process 180 -bottomRoutingLayer METAL2 -topRoutingLayer METAL6
setAnalysisMode -analysisType onChipVariation -cppr both
# Keep CTS skew; avoid further post-route clock movement while repairing data.
setOptMode -usefulSkewPostRoute false
setExtractRCMode -engine postRoute -effortLevel low -tQuantusForPostRoute false
setPlaceMode -place_global_ignore_scan true -place_global_reorder_scan false
setNanoRouteMode -drouteFixAntenna true -routeInsertAntennaDiode true -routeAntennaCellName ANTENNABWP7T
set opt_max_density 0.99
if {[info exists env(FLOW_OPT_MAX_DENSITY)]} {set opt_max_density $env(FLOW_OPT_MAX_DENSITY)}
if {![string is double -strict $opt_max_density] || $opt_max_density <= 0 || $opt_max_density >= 1} {error "Invalid optimization density bound"}
setOptMode -maxDensity $opt_max_density
if {[info exists env(FLOW_FIX_ROUTE_SETUP)] && $env(FLOW_FIX_ROUTE_SETUP) eq "1"} {
    # Reserve slack for incremental routing/extraction after cell optimization.
    set setup_margin 1.0
    if {[info exists env(FLOW_SETUP_MARGIN_NS)]} {set setup_margin $env(FLOW_SETUP_MARGIN_NS)}
    if {![string is double -strict $setup_margin] || $setup_margin < 0.0} {error "Invalid setup margin"}
    setOptMode -maxDensity $opt_max_density -setupTargetSlack $setup_margin -fixHoldAllowSetupTnsDegrade false
    optDesign -postRoute -setup -expandedViews -outDir $out/reports/postRoute_setupFix
}
if {[info exists env(FLOW_FIX_ROUTE_HOLD)] && $env(FLOW_FIX_ROUTE_HOLD) eq "1"} {
    setOptMode -fixHoldAllowSetupTnsDegrade false -holdTargetSlack 0.20
    optDesign -postRoute -hold -expandedViews -outDir $out/reports/postRoute_holdFix
}
globalNetConnect VDD -type pgpin -pin VDD -all
globalNetConnect VSS -type pgpin -pin VSS -all
setFillerMode -core {FILL64BWP7T FILL32BWP7T FILL16BWP7T FILL8BWP7T FILL4BWP7T FILL2BWP7T FILL1BWP7T} -corePrefix FILLER -createRows false -diffCellViol true -ecoMode true -fitGap true -scheme locationFirst -honorPrerouteAsObs false -check_signal_drc true -add_fillers_with_drc false
# The library recommends incremental routing after filler insertion.
addFiller
ecoRoute -target
globalNetConnect VDD -type pgpin -pin VDD -all
globalNetConnect VSS -type pgpin -pin VSS -all
editTrim -nets {VDD VSS}
# Ensure the M2 landing metal overlaps the pad-to-M5-ring via stacks.
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/13_pg_contact_input.rpt
source $run_root/scripts/fix_pg_ring_contacts.tcl
mynpu_pg_ring::repair $out/reports/13_pg_contact_input.rpt
checkPlace $out/reports/13_final_place.rpt -ignoreOutOfCore
verify_drc -check_only default -limit 100000 -report $out/reports/13_final_drc.rpt
verifyConnectivity -type regular -error 100000 -report $out/reports/13_final_signal.rpt
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/13_final_pg.rpt
verifyProcessAntenna -report $out/reports/13_final_antenna.rpt
timeDesign -postRoute -expandedViews -outDir $out/reports/final_setup
timeDesign -postRoute -hold -expandedViews -outDir $out/reports/final_hold
# Keep mapped synthesis area separate from the implemented cell footprint.
report_area -depth 1 -detail > $out/reports/13_final_logical_area.rpt
report_area -depth 1 -detail -include_physical > $out/reports/13_final_physical_area.rpt
summaryReport -noHtml -outfile $out/reports/13_final_summary.rpt
set diode_report [open $out/reports/13_antenna_diodes.rpt w]
puts $diode_report "antenna_diodes [llength [dbGet -e top.insts.cell.name ANTENNABWP7T]]"
close $diode_report
source $run_root/scripts/report_implemented_area.tcl
report_implemented_area $out/reports
saveDesign $out/checkpoints/13_finished.enc
puts FLOW_STAGE_OK_CHIP_FINISH_COMMANDS_COMPLETED
exit
```

</details>

## 07　导出 GDS、DEF 与各角时序模型

导出沿用收尾阶段的单元位置，所以这一步的版图与上一步相似。streamOut 合并标准单元、PAD 和 SRAM 的 GDS，rcOut 和 write_sdf 分别输出寄生和延迟。

```tcl
defOut -routing $dest/mynpu_asic_top.def
streamOut $dest/mynpu_asic_top.gds.gz -mapFile $stdroot/Back_End/lef/tcb018gbwp7t_270a/techfiles/gds2.map -merge [list $stdroot/Back_End/gds/tcb018gbwp7t_270a/tcb018gbwp7t.gds $macro/RA1SHD_2048x32M8.gds $pdk/tpd018nv_280a/TSMCHOME/digital/Back_End/gds/tpd018nv_280a/mt_2/6lm/tpd018nv.gds $pdk/tpb018v_180a/TSMCHOME/digital/Back_End/gds/tpb018v_180a/cup/6lm/tpb018v.gds] -mode ALL -units 2000
rcOut -view func_tt_io -cUnit pF -spef $dest/mynpu_asic_top.spef.gz
    rcOut -view $view -cUnit pF -spef $dest/mynpu_asic_top.$view.spef.gz
    write_sdf -min_view $view -typ_view $view -max_view $view -recompute_delay_calc $dest/mynpu_asic_top.$view.sdf.gz
write_sdf -min_view func_ffm40_io -typ_view func_tt_io -max_view func_ss_io -recompute_delay_calc $dest/mynpu_asic_top.sdf.gz
```

![导出 GDS、DEF 与各角时序模型，Innovus 检查点 14_exported](images/mcmm-reference-core/14_exported.gif)

<details><summary>本阶段完整 Tcl</summary>

```tcl
set run_root [file normalize [file join [file dirname [info script]] ..]]
set out $run_root/mynpu/pnr
setMultiCpuUsage -localCpu 8
restoreDesign $out/checkpoints/13_finished.enc.dat mynpu_asic_top
set dest $out/outputs/final
file mkdir $dest
source $run_root/scripts/flow_paths.tcl
set stdroot $pdk/tcb018gbwp7t_290a/TSMCHOME/digital
defOut -routing $dest/mynpu_asic_top.def
set physical_excludes {FILL1BWP7T FILL2BWP7T FILL4BWP7T FILL8BWP7T FILL16BWP7T FILL32BWP7T FILL64BWP7T TAPCELLBWP7T PCORNER PFILLER20 PFILLER10 PFILLER5 PFILLER1 PFILLER05 PFILLER0005 PRCUT PAD60LU_OBV}
saveNetlist $dest/mynpu_asic_top.flat_lvs.v -excludeLeafCell -flat -phys -excludeCellInst $physical_excludes
saveNetlist $dest/mynpu_asic_top.hier_postpnr.v -excludeLeafCell -topModuleFirst -removePowerGround -excludeCellInst [concat $physical_excludes {DCAPBWP7T DCAP4BWP7T DCAP8BWP7T DCAP16BWP7T DCAP32BWP7T DCAP64BWP7T ANTENNABWP7T}]
write_lef_abstract -5.8 -cutObsMinSpacing -specifyTopLayer METAL6 $dest/mynpu_asic_top.lef
setStreamOutMode -labelAllPinShape true -virtualConnection false
streamOut $dest/mynpu_asic_top.gds.gz -mapFile $stdroot/Back_End/lef/tcb018gbwp7t_270a/techfiles/gds2.map -merge [list $stdroot/Back_End/gds/tcb018gbwp7t_270a/tcb018gbwp7t.gds $macro/RA1SHD_2048x32M8.gds $pdk/tpd018nv_280a/TSMCHOME/digital/Back_End/gds/tpd018nv_280a/mt_2/6lm/tpd018nv.gds $pdk/tpb018v_180a/TSMCHOME/digital/Back_End/gds/tpb018v_180a/cup/6lm/tpb018v.gds] -mode ALL -units 2000
write_sdc -view func_tt_io > $dest/mynpu_asic_top.sdc
write_sdc -path_adjust_only > $dest/mynpu_asic_top.path_adjust.tcl
setExtractRCMode -engine postRoute -effortLevel low -tQuantusForPostRoute false
if {![dbGet top.statusRCExtracted]} {extractRC}
# Keep the legacy TT file names, and export explicit model sets for each PVT.
rcOut -view func_tt_io -cUnit pF -spef $dest/mynpu_asic_top.spef.gz
foreach view {func_ss_io func_tt_io func_ff0_io func_ffm40_io} {
    write_sdc -view $view > $dest/mynpu_asic_top.$view.sdc
    rcOut -view $view -cUnit pF -spef $dest/mynpu_asic_top.$view.spef.gz
    write_sdf -min_view $view -typ_view $view -max_view $view -recompute_delay_calc $dest/mynpu_asic_top.$view.sdf.gz
}
# This convenience SDF combines PVT endpoints, not qualified RCmin/RCmax corners.
write_sdf -min_view func_ffm40_io -typ_view func_tt_io -max_view func_ss_io -recompute_delay_calc $dest/mynpu_asic_top.sdf.gz
saveDesign $out/checkpoints/14_exported.enc
puts FLOW_STAGE_OK_CHIP_FINAL_EXPORT
exit
```

</details>


## 本轮实测结果

| 工艺角 | Setup 最差裕量（ns） | Hold 最差裕量（ns） |
|---|---:|---:|
| func_ss_io | -4.347 | +0.258 |
| func_tt_io | +4.962 | +0.289 |
| func_ff0_io | +6.785 | +0.147 |
| func_ffm40_io | +6.932 | +0.134 |

本轮四角时序尚有违例。数据来自本轮 final_setup 和 final_hold 的全路径报告。

**13_final_drc**

```text
SHORT: ( Metal Short ) Regular Wire of Net i_soc/i_core_i_xbar/n_513 & Regular Wire of Net i_soc/i_core_i_xbar/n_635  ( METAL4 )
Bounds : ( 823.900, 976.170 ) ( 824.180, 979.910 )


  Total Violations : 2381 Viols.
```

**13_final_pg**

```text


Begin Summary
    Found no problems or warnings.
End Summary
```

**13_final_signal**

```text

Begin Summary
    2 Problem(s) (IMPVFC-98): Net has no global routing and no special routing.
    2 total info(s) created.
End Summary
```

**13_final_antenna**

```text
                Fact:  1.0000     PAR:1.9437e+03   Ratio:400.0000       (S.Area)

Total number of process antenna violations: 13
   Number of pins violated: 13
   Number of nets violated: 12
```
