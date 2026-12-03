# Replay only on the frozen SS-mapped netlist described in ../README.md.
# run_fullchip.py copies this file into RUN/scripts before execution.
set run_root [file normalize [file join [file dirname [info script]] ..]]
set out $run_root/mynpu/pnr
restoreDesign $out/checkpoints/31_physical_clean.enc.dat mynpu_asic_top
setMultiCpuUsage -localCpu 8
setAnalysisMode -analysisType onChipVariation -cppr both
# A diode connected through M5 cannot protect a gate during M4 etching.
# Rebuild the affected signal trees using only M2-M4 (M1 pin vias permitted).
set wanted [dict create {i_soc/i_core_all_gather_data[2][28]} {} {i_soc/i_core_i_debug/FE_PHN1761_i_dm_progbuf_4_6} {} {i_soc/i_core_i_stream/i_engine_n_124757} {}]
foreach np [dbGet top.nets] {
    set name [lindex [dbGet $np.name] 0]
    if {[dict exists $wanted $name]} {dict set wanted $name $np}
}
dict for {name np} $wanted {
    if {$np eq "" || $np eq "0x0"} {error "Cannot resolve physical net $name"}
    set wires [dbGet -e $np.wires]
    if {[llength $wires] == 0} {error "Expected existing physical routing on $name"}
    deselectAll
    foreach w $wires {dbSelectObj $w}
    foreach v [dbGet -e $np.vias] {dbSelectObj $v}
    editDelete -selected -type Regular
    deselectAll
    puts "LOW_LAYER_REROUTE $name wires_removed=[llength $wires] remaining=[llength [dbGet -e $np.wires]]"
    if {[llength [dbGet -e $np.wires]] != 0} {error "Incomplete route deletion for $name"}
}
setNanoRouteMode -routeWithTimingDriven true
dict for {name np} $wanted {
    setAttribute -net $name -top_preferred_routing_layer 4 -bottom_preferred_routing_layer 2 -preferred_routing_layer_effort hard
}
ecoRoute -target
checkPlace $out/reports/32_low_layer_place.rpt -ignoreOutOfCore
verify_drc -check_only default -limit 100000 -report $out/reports/32_low_layer_drc.rpt
verifyConnectivity -type regular -error 100000 -report $out/reports/32_low_layer_signal.rpt
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/32_low_layer_pg.rpt
verifyProcessAntenna -report $out/reports/32_low_layer_antenna.rpt
setExtractRCMode -engine postRoute -effortLevel low -tQuantusForPostRoute false
extractRC
timeDesign -postRoute -expandedViews -numPaths 100 -outDir $out/reports/low_layer_setup
timeDesign -postRoute -hold -expandedViews -numPaths 100 -outDir $out/reports/low_layer_hold
source $run_root/scripts/report_implemented_area.tcl
file mkdir $out/reports/low_layer_area
report_implemented_area $out/reports/low_layer_area
saveDesign $out/checkpoints/32_low_layer_clean.enc
puts FLOW_STAGE_OK_CHIP_FINISH_COMMANDS_COMPLETED
exit
