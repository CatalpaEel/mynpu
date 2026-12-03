# Replay only on the frozen SS-mapped netlist described in ../README.md.
# run_fullchip.py copies this file into RUN/scripts before execution.
set run_root [file normalize [file join [file dirname [info script]] ..]]
set out $run_root/mynpu/pnr
restoreDesign $out/checkpoints/32_low_layer_clean.enc.dat mynpu_asic_top
setMultiCpuUsage -localCpu 8
setAnalysisMode -analysisType onChipVariation -cppr both
# A diode connected through M5 cannot protect a gate during M4 etching.
# Rebuild the affected signal trees using only M2-M4 (M1 pin vias permitted).
setNanoRouteMode -routeWithTimingDriven false
verify_drc -check_only default -limit 100000 -report $out/reports/33_pre_fix_drc.rpt
ecoRoute -fix_drc
globalNetConnect VDD -type pgpin -pin VDD -all
globalNetConnect VSS -type pgpin -pin VSS -all
editTrim -nets {VDD VSS}
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/33_pg_contact_input.rpt
source $run_root/scripts/fix_pg_ring_contacts_m23.tcl
mynpu_pg_ring::repair $out/reports/33_pg_contact_input.rpt
checkPlace $out/reports/33_detail_clean_place.rpt -ignoreOutOfCore
verify_drc -check_only default -limit 100000 -report $out/reports/33_detail_clean_drc.rpt
verifyConnectivity -type regular -error 100000 -report $out/reports/33_detail_clean_signal.rpt
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/33_detail_clean_pg.rpt
verifyProcessAntenna -report $out/reports/33_detail_clean_antenna.rpt
setExtractRCMode -engine postRoute -effortLevel low -tQuantusForPostRoute false
extractRC
timeDesign -postRoute -expandedViews -numPaths 100 -outDir $out/reports/detail_clean_setup
timeDesign -postRoute -hold -expandedViews -numPaths 100 -outDir $out/reports/detail_clean_hold
source $run_root/scripts/report_implemented_area.tcl
file mkdir $out/reports/detail_clean_area
report_implemented_area $out/reports/detail_clean_area
saveDesign $out/checkpoints/33_detail_clean_clean.enc
puts FLOW_STAGE_OK_CHIP_FINISH_COMMANDS_COMPLETED
exit
