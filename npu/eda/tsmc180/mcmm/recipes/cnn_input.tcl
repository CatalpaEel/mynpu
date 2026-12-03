# Replay only on the frozen SS-mapped netlist described in ../README.md.
# run_fullchip.py copies this file into RUN/scripts before execution.
set run_root [file normalize [file join [file dirname [info script]] ..]]
set out $run_root/mynpu/pnr
restoreDesign $out/checkpoints/29_cnn_tail_drive.enc.dat mynpu_asic_top
setMultiCpuUsage -localCpu 8
setAnalysisMode -analysisType onChipVariation -cppr both
setOptMode -usefulSkewPostRoute false
setPlaceMode -place_global_ignore_scan true -place_global_reorder_scan false -place_detail_eco_max_distance 400
deleteFiller -prefix FILLER
# Resize in place, then find a nearby same-row location clear of fixed taps.
set quant_places [dict create]
set ptr [lindex [dbGet top.insts.name {i_soc/i_core_i_cnn/i_mac_mul_31_26_I7_g1648} -p] 0]
set xy [dbGet $ptr.pt]
if {[llength $xy] == 1} {set xy [lindex $xy 0]}
dict set quant_places {i_soc/i_core_i_cnn/i_mac_mul_31_26_I7_g1648} [list $xy [lindex [dbGet $ptr.orient] 0] 16.240 3.920]
set ptr [lindex [dbGet top.insts.name {i_soc/i_core_i_cnn/i_mac_mul_31_26_I7_g1614} -p] 0]
set xy [dbGet $ptr.pt]
if {[llength $xy] == 1} {set xy [lindex $xy 0]}
dict set quant_places {i_soc/i_core_i_cnn/i_mac_mul_31_26_I7_g1614} [list $xy [lindex [dbGet $ptr.orient] 0] 16.240 3.920]
set ptr [lindex [dbGet top.insts.name {i_soc/i_core_i_cnn/i_mac_mul_31_26_I7_g1699} -p] 0]
set xy [dbGet $ptr.pt]
if {[llength $xy] == 1} {set xy [lindex $xy 0]}
dict set quant_places {i_soc/i_core_i_cnn/i_mac_mul_31_26_I7_g1699} [list $xy [lindex [dbGet $ptr.orient] 0] 6.160 3.920]
set ptr [lindex [dbGet top.insts.name {i_soc/i_core_i_cnn/g8740__7410} -p] 0]
set xy [dbGet $ptr.pt]
if {[llength $xy] == 1} {set xy [lindex $xy 0]}
dict set quant_places {i_soc/i_core_i_cnn/g8740__7410} [list $xy [lindex [dbGet $ptr.orient] 0] 6.160 3.920]
set ptr [lindex [dbGet top.insts.name {i_soc/i_core_i_stream/i_engine_g143677} -p] 0]
set xy [dbGet $ptr.pt]
if {[llength $xy] == 1} {set xy [lindex $xy 0]}
dict set quant_places {i_soc/i_core_i_stream/i_engine_g143677} [list $xy [lindex [dbGet $ptr.orient] 0] 10.080 3.920]
setEcoMode -batchMode true -refinePlace false -updateTiming false
ecoChangeCell -inst {i_soc/i_core_i_cnn/i_mac_mul_31_26_I7_g1648} -cell FA1D2BWP7T
ecoChangeCell -inst {i_soc/i_core_i_cnn/i_mac_mul_31_26_I7_g1614} -cell FA1D2BWP7T
ecoChangeCell -inst {i_soc/i_core_i_cnn/i_mac_mul_31_26_I7_g1699} -cell MAOI22D2BWP7T
ecoChangeCell -inst {i_soc/i_core_i_cnn/g8740__7410} -cell CKXOR2D2BWP7T
ecoChangeCell -inst {i_soc/i_core_i_stream/i_engine_g143677} -cell AOI222D2BWP7T
setEcoMode -batchMode false -refinePlace true -updateTiming true
set core_box [lindex [dbGet top.fPlan.coreBox] 0]
lassign $core_box core_x0 core_y0 core_x1 core_y1
dict for {inst record} $quant_places {
    lassign $record xy orientation width height
    lassign $xy old_x y
    set chosen {}
    for {set distance 0} {$distance <= 40 && [llength $chosen] == 0} {incr distance} {
        set offsets [expr {$distance == 0 ? [list 0] : [list [expr {-$distance}] $distance]}]
        foreach offset $offsets {
            set x [expr {$old_x+0.56*$offset}]
            set x1 [expr {$x+$width}]
            set y1 [expr {$y+$height}]
            if {$x < $core_x0 || $x1 > $core_x1 || $y < $core_y0 || $y1 > $core_y1} {continue}
            set clear true
            foreach obj [dbQuery -areas [list [list $x $y $x1 $y1]] -objType inst] {
                if {$obj eq "0x0" || [lindex [dbGet $obj.name] 0] eq $inst} {continue}
                if {[dbGet $obj.pStatus] ni {fixed cover}} {continue}
                set box [dbGet $obj.box]
                if {[llength $box] == 1} {set box [lindex $box 0]}
                lassign $box bx0 by0 bx1 by1
                if {$x < $bx1-0.001 && $x1 > $bx0+0.001 && $y < $by1-0.001 && $y1 > $by0+0.001} {set clear false;break}
            }
            if {$clear} {set chosen [list $x $y];break}
        }
    }
    if {[llength $chosen] != 2} {error "No safe local location for $inst; preserve well taps"}
    lassign $chosen x y
    placeInstance $inst $x $y $orientation -fixed
    puts "QUANT_LOCAL_DRIVER_FIXED $inst $xy -> $x $y $orientation"
}
refinePlace
checkPlace $out/reports/30_cnn_input_before_route_place.rpt -ignoreOutOfCore
set pf [open $out/reports/30_cnn_input_before_route_place.rpt r]
set placement_text [read $pf]
close $pf
if {[regexp {Total instances with placement violations: ([1-9][0-9]*)} $placement_text] || ![regexp {Number of Unplaced Instances = 0} $placement_text]} {error "Do not route illegal quant ECO placement"}
globalNetConnect VDD -type pgpin -pin VDD -all
globalNetConnect VSS -type pgpin -pin VSS -all
# Rebuild the remaining RF route rather than keeping its old M5 topology.
setNanoRouteMode -routeWithTimingDriven true
ecoRoute -target
verify_drc -check_only default -limit 100000 -report $out/reports/30_cnn_input_before_drc_fix.rpt
setNanoRouteMode -routeWithTimingDriven false
ecoRoute -fix_drc
setFillerMode -core {FILL64BWP7T FILL32BWP7T FILL16BWP7T FILL8BWP7T FILL4BWP7T FILL2BWP7T FILL1BWP7T} -corePrefix FILLER -createRows false -diffCellViol true -ecoMode true -fitGap true -scheme locationFirst -honorPrerouteAsObs false -check_signal_drc true -add_fillers_with_drc false
addFiller
setNanoRouteMode -routeWithTimingDriven false
ecoRoute -fix_drc
globalNetConnect VDD -type pgpin -pin VDD -all
globalNetConnect VSS -type pgpin -pin VSS -all
editTrim -nets {VDD VSS}
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/30_cnn_input_pg_contact_input.rpt
source $run_root/scripts/fix_pg_ring_contacts.tcl
mynpu_pg_ring::repair $out/reports/30_cnn_input_pg_contact_input.rpt
checkPlace $out/reports/30_cnn_input_place.rpt -ignoreOutOfCore
verify_drc -check_only default -limit 100000 -report $out/reports/30_cnn_input_drc.rpt
verifyConnectivity -type regular -error 100000 -report $out/reports/30_cnn_input_signal.rpt
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/30_cnn_input_pg.rpt
verifyProcessAntenna -report $out/reports/30_cnn_input_antenna.rpt
setExtractRCMode -engine postRoute -effortLevel low -tQuantusForPostRoute false
extractRC
timeDesign -postRoute -expandedViews -numPaths 100 -outDir $out/reports/cnn_input_setup
timeDesign -postRoute -hold -expandedViews -numPaths 100 -outDir $out/reports/cnn_input_hold
source $run_root/scripts/report_implemented_area.tcl
file mkdir $out/reports/cnn_input_area
report_implemented_area $out/reports/cnn_input_area
saveDesign $out/checkpoints/30_cnn_input_drive.enc
puts FLOW_STAGE_OK_CHIP_FINISH_COMMANDS_COMPLETED
exit
