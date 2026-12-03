# Frozen-netlist replay only; see ../README.md.
set run_root [file normalize [file join [file dirname [info script]] ..]]
set out $run_root/mynpu/pnr
restoreDesign $out/checkpoints/40_mcmm_final.enc.dat mynpu_asic_top
setMultiCpuUsage -localCpu 8
setAnalysisMode -analysisType onChipVariation -cppr both
# A diode connected through M5 cannot protect a gate during M4 etching.
# Rebuild the affected signal trees using only M2-M4 (M1 pin vias permitted).
createRouteBlk -name MCMM_IO_M2_WIDE_GUARD -box {1350 1834.2 1410 1835.0} -layer METAL2
set wanted [dict create {i_soc/i_core_i_quant/biased[63]} {}]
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
# PG is already connected. Do not let signal ECO/trim rewrite its landing metal.
setAttribute -net VDD -skip_routing true
setAttribute -net VSS -skip_routing true
ecoRoute -target
checkPlace $out/reports/42_io_guard_place.rpt -ignoreOutOfCore
verify_drc -check_only default -limit 100000 -report $out/reports/42_io_guard_drc.rpt
verifyConnectivity -type regular -error 100000 -report $out/reports/42_io_guard_signal.rpt
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/42_io_guard_pg.rpt
verifyProcessAntenna -report $out/reports/42_io_guard_antenna.rpt
setExtractRCMode -engine postRoute -effortLevel low -tQuantusForPostRoute false
extractRC
timeDesign -postRoute -expandedViews -numPaths 100 -outDir $out/reports/io_guard_setup
timeDesign -postRoute -hold -expandedViews -numPaths 100 -outDir $out/reports/io_guard_hold
source $run_root/scripts/report_implemented_area.tcl
file mkdir $out/reports/io_guard_area
report_implemented_area $out/reports/io_guard_area
saveDesign $out/checkpoints/42_io_guard_clean.enc
puts FLOW_STAGE_OK_CHIP_FINISH_COMMANDS_COMPLETED
exit
