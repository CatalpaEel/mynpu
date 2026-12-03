foreach name [dbGet top.fPlan.pBlkgs.name MCMM_RESERVE_*] {
 if {$name ne "0x0"} {deletePlaceBlockage -type partial $name}
}
foreach pattern {i_soc/i_core_i_debug/*_reg* i_soc/i_core_i_xbar/i_stream_routes_rdata_o_reg* i_soc/i_core_i_stream/i_engine_cfg_reg* i_soc/i_core_i_quant/*_reg* i_soc/i_core_i_mmio/mq_reg* i_soc/i_core_i_mmio/vq_reg*} {
 foreach inst [dbGet top.insts.name $pattern] {
  if {$inst ne "0x0"} {deleteInstPad $inst}
 }
}
setPlaceMode -place_detail_honor_inst_pad false
puts MCMM_HOLD_RESERVE_RELEASED

deletePlaceBlockage -type partial MCMM_DEBUG_RESERVE
