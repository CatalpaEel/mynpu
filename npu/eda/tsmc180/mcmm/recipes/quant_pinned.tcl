# Replay only on the frozen SS-mapped netlist described in ../README.md.
# run_fullchip.py copies this file into RUN/scripts before execution.
set run_root [file normalize [file join [file dirname [info script]] ..]]
set out $run_root/mynpu/pnr
restoreDesign $out/checkpoints/13_finished.enc.dat mynpu_asic_top
setMultiCpuUsage -localCpu 8
setAnalysisMode -analysisType onChipVariation -cppr both
setOptMode -usefulSkewPostRoute false
setPlaceMode -place_global_ignore_scan true -place_global_reorder_scan false -place_detail_eco_max_distance 400
deleteFiller -prefix FILLER
# Preserve the critical carry-chain locality while increasing cell width.
set quant_locations [dict create]
foreach inst {i_soc/i_core_i_quant/mul_187_41_g22181 i_soc/i_core_i_quant/mul_187_41_g22096} {
    set ptr [lindex [dbGet top.insts.name $inst -p] 0]
    set xy [dbGet $ptr.pt]
    if {[llength $xy] == 1} {set xy [lindex $xy 0]}
    dict set quant_locations $inst [list $xy [lindex [dbGet $ptr.orient] 0]]
}
setEcoMode -batchMode true -refinePlace false -updateTiming false
ecoChangeCell -inst {i_soc/i_core_i_quant/mul_187_41_g22181} -cell FA1D2BWP7T
ecoChangeCell -inst {i_soc/i_core_i_quant/mul_187_41_g22096} -cell FA1D2BWP7T
setEcoMode -batchMode false -refinePlace true -updateTiming true
set quant_boxes {}
dict for {inst record} $quant_locations {
    lassign $record xy orientation
    lassign $xy x y
    # Grow leftward: the original right edge abuts the fixed WELLTAP_6804.
    if {$inst eq "i_soc/i_core_i_quant/mul_187_41_g22096"} {set x [expr {$x-3.36}]}
    foreach box $quant_boxes {
        lassign $box bx0 by0 bx1 by1
        if {$y < $by1-0.001 && $y+3.92 > $by0+0.001 && $x < $bx1-0.001 && $x+16.24 > $bx0+0.001} {set x $bx1}
    }
    placeInstance $inst $x $y $orientation -fixed
    lappend quant_boxes [list $x $y [expr {$x+16.24}] [expr {$y+3.92}]]
    puts "QUANT_LOCALITY_FIXED $inst $xy -> $x $y $orientation"
}
# Allow nearby logic to ripple into free sites rather than moving the adder
# hundreds of microns to a pre-existing full-width gap.
refinePlace
checkPlace $out/reports/26_quant_pinned_before_route_place.rpt -ignoreOutOfCore
set pf [open $out/reports/26_quant_pinned_before_route_place.rpt r]
set placement_text [read $pf]
close $pf
if {[regexp {Total instances with placement violations: ([1-9][0-9]*)} $placement_text] || ![regexp {Number of Unplaced Instances = 0} $placement_text]} {error "Do not route illegal quant ECO placement"}
globalNetConnect VDD -type pgpin -pin VDD -all
globalNetConnect VSS -type pgpin -pin VSS -all
ecoRoute -target
verify_drc -check_only default -limit 100000 -report $out/reports/26_quant_pinned_before_drc_fix.rpt
ecoRoute -fix_drc
setFillerMode -core {FILL64BWP7T FILL32BWP7T FILL16BWP7T FILL8BWP7T FILL4BWP7T FILL2BWP7T FILL1BWP7T} -corePrefix FILLER -createRows false -diffCellViol true -ecoMode true -fitGap true -scheme locationFirst -honorPrerouteAsObs false -check_signal_drc true -add_fillers_with_drc false
addFiller
ecoRoute -fix_drc
globalNetConnect VDD -type pgpin -pin VDD -all
globalNetConnect VSS -type pgpin -pin VSS -all
editTrim -nets {VDD VSS}
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/26_quant_pinned_pg_contact_input.rpt
source $run_root/scripts/fix_pg_ring_contacts.tcl
mynpu_pg_ring::repair $out/reports/26_quant_pinned_pg_contact_input.rpt
checkPlace $out/reports/26_quant_pinned_place.rpt -ignoreOutOfCore
verify_drc -check_only default -limit 100000 -report $out/reports/26_quant_pinned_drc.rpt
verifyConnectivity -type regular -error 100000 -report $out/reports/26_quant_pinned_signal.rpt
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/26_quant_pinned_pg.rpt
verifyProcessAntenna -report $out/reports/26_quant_pinned_antenna.rpt
setExtractRCMode -engine postRoute -effortLevel low -tQuantusForPostRoute false
extractRC
timeDesign -postRoute -expandedViews -numPaths 100 -outDir $out/reports/quant_pinned_setup
timeDesign -postRoute -hold -expandedViews -numPaths 100 -outDir $out/reports/quant_pinned_hold
source $run_root/scripts/report_implemented_area.tcl
file mkdir $out/reports/quant_pinned_area
report_implemented_area $out/reports/quant_pinned_area
saveDesign $out/checkpoints/26_quant_pinned_drive.enc
puts FLOW_STAGE_OK_CHIP_FINISH_COMMANDS_COMPLETED
exit
