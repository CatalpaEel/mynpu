# Reserve distributed local capacity before placement; release before hold ECO.
lassign [lindex [dbGet top.fPlan.coreBox] 0] rx0 ry0 rx1 ry1
set reserve_id 0
foreach fx {0.50 0.70 0.88} {
 foreach fy {0.15 0.40 0.65 0.85} {
  set cx [expr {$rx0+($rx1-$rx0)*$fx}]
  set cy [expr {$ry0+($ry1-$ry0)*$fy}]
  createPlaceBlockage -name MCMM_RESERVE_$reserve_id -type partial -density 70 -box [list [expr {$cx-40}] [expr {$cy-40}] [expr {$cx+40}] [expr {$cy+40}]]
  incr reserve_id
 }
}
puts "MCMM_RESERVED_PATCHES $reserve_id"
# Short-path endpoint families identified in FF baseline reports.
setPlaceMode -place_detail_honor_inst_pad true
set padded 0
foreach pattern {i_soc/i_core_i_debug/*_reg* i_soc/i_core_i_xbar/i_stream_routes_rdata_o_reg* i_soc/i_core_i_stream/i_engine_cfg_reg* i_soc/i_core_i_quant/*_reg* i_soc/i_core_i_mmio/mq_reg* i_soc/i_core_i_mmio/vq_reg*} {
 foreach inst [dbGet top.insts.name $pattern] {
  if {$inst ne "0x0"} {specifyInstPad $inst -right 4;incr padded}
 }
}
puts "MCMM_PADDED_HOLD_ENDPOINTS $padded"

createPlaceBlockage -name MCMM_DEBUG_RESERVE -type partial -density 50 -box {240 850 550 1180}
