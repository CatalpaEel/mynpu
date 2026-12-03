source $run_root/scripts/flow_paths.tcl
set stdroot $pdk/tcb018gbwp7t_290a/TSMCHOME/digital
set timing $stdroot/Front_End/timing_power_noise/NLDM/tcb018gbwp7t_270a
set iotiming $pdk/tpd018nv_280a/TSMCHOME/digital/Front_End/timing_power_noise/NLDM/tpd018nv_280a
set captab $stdroot/Back_End/lef/tcb018gbwp7t_270a/techfiles/captable/t018lo_1p6m_typical.captable
foreach {corner stdlib iolib sramlib temp} {
    ss tcb018gbwp7twc.lib tpd018nvwc.lib RA1SHD_2048x32M8_ss_1p62_125C_syn.lib 125
    ff0 tcb018gbwp7tbc.lib tpd018nvbc.lib RA1SHD_2048x32M8_ff_1p98_0C_syn.lib 0
    ffm40 tcb018gbwp7tlt.lib tpd018nvlt.lib RA1SHD_2048x32M8_ff_1p98_-40C_syn.lib -40
} {
    create_library_set -name lib_${corner}_io -timing [list $timing/$stdlib $iotiming/$iolib $macro/$sramlib]
    create_rc_corner -name rc_$corner -T $temp -cap_table $captab
    create_delay_corner -name delay_${corner}_io -library_set lib_${corner}_io -rc_corner rc_$corner
    create_analysis_view -name func_${corner}_io -constraint_mode func -delay_corner delay_${corner}_io
}
set mcmm_views {func_tt_io func_ss_io func_ff0_io func_ffm40_io}
set_analysis_view -setup $mcmm_views -hold $mcmm_views
setAnalysisMode -analysisType onChipVariation -cppr both
setDelayCalMode -SIAware false
