# Replay only on the frozen SS-mapped netlist described in ../README.md.
# run_fullchip.py copies this file into RUN/scripts before execution.
set run_root [file normalize [file join [file dirname [info script]] ..]]
set out $run_root/mynpu/pnr
restoreDesign $out/checkpoints/15_drc_clean.enc.dat mynpu_asic_top
setMultiCpuUsage -localCpu 8
setAnalysisMode -analysisType onChipVariation -cppr both
# A diode connected through M5 cannot protect a gate during M4 etching.
# Rebuild the affected signal trees using only M2-M4 (M1 pin vias permitted).
deleteFiller -prefix FILLER
source $run_root/scripts/repair_antenna_diodes.tcl
repair_reported_antenna $out/reports/33_detail_clean_antenna.rpt
setNanoRouteMode -drouteFixAntenna true -routeInsertAntennaDiode true -routeAntennaCellName ANTENNABWP7T
ecoRoute -target
addFiller
ecoRoute -target
checkPlace $out/reports/34_antenna_clean_place.rpt -ignoreOutOfCore
verify_drc -check_only default -limit 100000 -report $out/reports/34_antenna_clean_drc.rpt
verifyConnectivity -type regular -error 100000 -report $out/reports/34_antenna_clean_signal.rpt
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/34_antenna_clean_pg.rpt
verifyProcessAntenna -report $out/reports/34_antenna_clean_antenna.rpt
setExtractRCMode -engine postRoute -effortLevel low -tQuantusForPostRoute false
extractRC
timeDesign -postRoute -expandedViews -numPaths 100 -outDir $out/reports/antenna_clean_setup
timeDesign -postRoute -hold -expandedViews -numPaths 100 -outDir $out/reports/antenna_clean_hold
source $run_root/scripts/report_implemented_area.tcl
file mkdir $out/reports/antenna_clean_area
report_implemented_area $out/reports/antenna_clean_area
saveDesign $out/checkpoints/16_antenna_clean.enc
puts FLOW_STAGE_OK_CHIP_FINISH_COMMANDS_COMPLETED
exit
