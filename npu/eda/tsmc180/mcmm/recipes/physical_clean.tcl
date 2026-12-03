# Replay only on the frozen SS-mapped netlist described in ../README.md.
# run_fullchip.py copies this file into RUN/scripts before execution.
set run_root [file normalize [file join [file dirname [info script]] ..]]
set out $run_root/mynpu/pnr
restoreDesign $out/checkpoints/30_cnn_input_drive.enc.dat mynpu_asic_top
setMultiCpuUsage -localCpu 8
setAnalysisMode -analysisType onChipVariation -cppr both
setOptMode -usefulSkewPostRoute false
setPlaceMode -place_global_ignore_scan true -place_global_reorder_scan false -place_detail_eco_max_distance 400
deleteFiller -prefix FILLER
attachDiode -diodeCell ANTENNABWP7T -pin {i_soc/i_core_i_xbar/mmio_wdata_o_reg[24]} D -prefix MCMM_ANT_CLEAN
attachDiode -diodeCell ANTENNABWP7T -pin {i_soc/i_core_i_stream/i_engine_g142705} B2 -prefix MCMM_ANT_CLEAN
attachDiode -diodeCell ANTENNABWP7T -pin {i_soc/i_core_i_debug/g87293} A2 -prefix MCMM_ANT_CLEAN
attachDiode -diodeCell ANTENNABWP7T -pin {i_soc/i_core_i_stream/i_engine_g143062} B2 -prefix MCMM_ANT_CLEAN
refinePlace
checkPlace $out/reports/31_clean_before_route_place.rpt -ignoreOutOfCore
set pf [open $out/reports/31_clean_before_route_place.rpt r]
set placement_text [read $pf]
close $pf
if {[regexp {Total instances with placement violations: ([1-9][0-9]*)} $placement_text] || ![regexp {Number of Unplaced Instances = 0} $placement_text]} {error "Do not route illegal physical-clean placement"}
globalNetConnect VDD -type pgpin -pin VDD -all
globalNetConnect VSS -type pgpin -pin VSS -all
editDelete -net {i_soc/i_core_i_stream/i_engine_n_123379} -type Regular
setNanoRouteMode -routeWithTimingDriven true
ecoRoute -target
verify_drc -check_only default -limit 100000 -report $out/reports/31_clean_before_drc_fix.rpt
setNanoRouteMode -routeWithTimingDriven false
ecoRoute -fix_drc
setFillerMode -core {FILL64BWP7T FILL32BWP7T FILL16BWP7T FILL8BWP7T FILL4BWP7T FILL2BWP7T FILL1BWP7T} -corePrefix FILLER -createRows false -diffCellViol true -ecoMode true -fitGap true -scheme locationFirst -honorPrerouteAsObs false -check_signal_drc true -add_fillers_with_drc false
addFiller
ecoRoute -fix_drc
globalNetConnect VDD -type pgpin -pin VDD -all
globalNetConnect VSS -type pgpin -pin VSS -all
editTrim -nets {VDD VSS}
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/31_clean_pg_contact_input.rpt
source $run_root/scripts/fix_pg_ring_contacts.tcl
mynpu_pg_ring::repair $out/reports/31_clean_pg_contact_input.rpt
checkPlace $out/reports/31_clean_place.rpt -ignoreOutOfCore
verify_drc -check_only default -limit 100000 -report $out/reports/31_clean_drc.rpt
verifyConnectivity -type regular -error 100000 -report $out/reports/31_clean_signal.rpt
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/31_clean_pg.rpt
verifyProcessAntenna -report $out/reports/31_clean_antenna.rpt
setExtractRCMode -engine postRoute -effortLevel low -tQuantusForPostRoute false
extractRC
timeDesign -postRoute -expandedViews -numPaths 100 -outDir $out/reports/physical_clean_setup
timeDesign -postRoute -hold -expandedViews -numPaths 100 -outDir $out/reports/physical_clean_hold
source $run_root/scripts/report_implemented_area.tcl
file mkdir $out/reports/physical_clean_area
report_implemented_area $out/reports/physical_clean_area
saveDesign $out/checkpoints/31_physical_clean.enc
puts FLOW_STAGE_OK_CHIP_FINISH_COMMANDS_COMPLETED
exit
