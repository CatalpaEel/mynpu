# Replay only on the frozen SS-mapped netlist described in ../README.md.
# run_fullchip.py copies this file into RUN/scripts before execution.
set run_root [file normalize [file join [file dirname [info script]] ..]]
set out $run_root/mynpu/pnr
restoreDesign $out/checkpoints/16_antenna_clean.enc.dat mynpu_asic_top
setMultiCpuUsage -localCpu 8
setAnalysisMode -analysisType onChipVariation -cppr both
# A diode connected through M5 cannot protect a gate during M4 etching.
# Rebuild the affected signal trees using only M2-M4 (M1 pin vias permitted).
setDesignMode -process 180 -bottomRoutingLayer METAL2 -topRoutingLayer METAL6
setNanoRouteMode -routeWithTimingDriven false -drouteFixAntenna true -routeInsertAntennaDiode true -routeAntennaCellName ANTENNABWP7T
setAttribute -net FE_OFN2280_i_core_cnn_rf_sink_wdata_2 -top_preferred_routing_layer 4 -bottom_preferred_routing_layer 2 -preferred_routing_layer_effort hard
set np [dbGet -p top.nets.name FE_OFN2280_i_core_cnn_rf_sink_wdata_2]
if {$np eq "0x0"} {error "Antenna net missing"}
deselectAll
foreach w [dbGet -e $np.wires] {dbSelectObj $w}
foreach v [dbGet -e $np.vias] {dbSelectObj $v}
editDelete -selected -type Regular
deselectAll
ecoRoute -target
setDesignMode -process 180 -bottomRoutingLayer METAL2 -topRoutingLayer METAL6
checkPlace $out/reports/35_low_clean_place.rpt -ignoreOutOfCore
verify_drc -check_only default -limit 100000 -report $out/reports/35_low_clean_drc.rpt
verifyConnectivity -type regular -error 100000 -report $out/reports/35_low_clean_signal.rpt
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/35_low_clean_pg.rpt
verifyProcessAntenna -report $out/reports/35_low_clean_antenna.rpt
setExtractRCMode -engine postRoute -effortLevel low -tQuantusForPostRoute false
extractRC
timeDesign -postRoute -expandedViews -numPaths 100 -outDir $out/reports/low_clean_setup
timeDesign -postRoute -hold -expandedViews -numPaths 100 -outDir $out/reports/low_clean_hold
source $run_root/scripts/report_implemented_area.tcl
file mkdir $out/reports/low_clean_area
report_implemented_area $out/reports/low_clean_area
saveDesign $out/checkpoints/17_low_clean.enc
puts FLOW_STAGE_OK_CHIP_FINISH_COMMANDS_COMPLETED
exit
