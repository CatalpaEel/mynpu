# Replay only on the frozen SS-mapped netlist described in ../README.md.
# run_fullchip.py copies this file into RUN/scripts before execution.
set run_root [file normalize [file join [file dirname [info script]] ..]]
set out $run_root/mynpu/pnr
restoreDesign $out/checkpoints/33_detail_clean_clean.enc.dat mynpu_asic_top
setMultiCpuUsage -localCpu 8
setAnalysisMode -analysisType onChipVariation -cppr both
# A diode connected through M5 cannot protect a gate during M4 etching.
# Rebuild the affected signal trees using only M2-M4 (M1 pin vias permitted).
# Reconnect only the top VDD PAD whose terminal is reported open.
sroute -nets {VDD} -connect {padPin} -area {250 1820 720 1920} -connectInsideArea -padPinTarget {ring} -padPinPortConnect {allPort allGeom} -padPinLayerRange {METAL2 METAL2} -layerChangeRange {METAL2 METAL5} -allowLayerChange 1 -allowJogging 1 -targetViaLayerRange {METAL2 METAL5} -crossoverViaLayerRange {METAL2 METAL5} -detailed_log
checkPlace $out/reports/37_pg_inner_place.rpt -ignoreOutOfCore
verify_drc -check_only default -limit 100000 -report $out/reports/37_pg_inner_drc.rpt
verifyConnectivity -type regular -error 100000 -report $out/reports/37_pg_inner_signal.rpt
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/37_pg_inner_pg.rpt
verifyProcessAntenna -report $out/reports/37_pg_inner_antenna.rpt
setExtractRCMode -engine postRoute -effortLevel low -tQuantusForPostRoute false
extractRC
timeDesign -postRoute -expandedViews -numPaths 100 -outDir $out/reports/pg_inner_setup
timeDesign -postRoute -hold -expandedViews -numPaths 100 -outDir $out/reports/pg_inner_hold
source $run_root/scripts/report_implemented_area.tcl
file mkdir $out/reports/pg_inner_area
report_implemented_area $out/reports/pg_inner_area
saveDesign $out/checkpoints/37_pg_inner_clean.enc
puts FLOW_STAGE_OK_CHIP_FINISH_COMMANDS_COMPLETED
exit
