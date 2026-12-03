# 多PVT时序流程（2026-11-26）

旧版只在TT25下综合/CTS和修hold，不能将其+0.020ns余量外推到其他角。本轮已独立完成SS驱动综合、多角PNR和新GDS课程检查。最终SS setup +0.043ns、最差hold +0.200ns；详细证据和严格LVS/ERC残项见报告，不能用旧TT结果代替。

| 视图 | 标准单元 | SRAM | IO |
| --- | --- | --- | --- |
| TT25 | 1.8V / 25°C | TT 1.8V / 25°C | 3.3V / 25°C |
| SS125 | 1.62V / 125°C | SS 1.62V / 125°C | 3.0V / 125°C |
| FF0 | 1.98V / 0°C | FF 1.98V / 0°C | 3.6V / 0°C |
| FF−40 | 1.98V / −40°C | FF 1.98V / −40°C | 3.6V / −40°C |

四个视图均参与setup和hold；默认SS作为setup首视图、FF−40作为hold首视图。SS综合目标18ns，最终系统时钟仍20ns；setup/hold不确定度未放宽。用现有1P6M typical captable按各温度提取；这不是qualified RCmin/RCmax，也不包含新的AOCV/POCV或IR/EM签核。没有完整配套SRAM/IO模型的角，不用其他角冒充。

新准备的运行默认使用SS核心映射：

```bash
python3.12 npu/eda/tsmc180/prepare_run.py \
  --out ../eda-runs/NEW_SS_CORE --synth-corner ss --effort high \
  --clock-gating --preserve-unit-boundaries --synth-period 18 --report-period 20
```

`--synth-corner tt`仅保留给明确的对照试验，不意味着可跳过SS检查。核心综合完成后按原prepare_chip流程创建新封装；MMMC由新的`fullchip/chip_mmmc.tcl`生成，库文件路径与哈希记录到manifest。

## 布局时预留修复能力

- Die仍1950µm，默认使用原始 core box `{130.48 129.36 1819.84 1819.84}`。下述已收敛的紧凑版仅用于历史对照。
- 全局局部密度目标由0.98降到0.94。
- 12个80×80µm区域以70% partial placement density预留分散容量。
- 按FF基线中的短路径端点族，在Debug、XBAR stream返回寄存器、CNN活动配置、Quant寄存器及Matrix/Vector队列实例右侧保留4个site；detail placement也遵守padding。
- 在两SRAM之间Debug区域`{240 850 550 1180}`设置50% partial blockage；合计3791个端点实例padding。preCTS setup目标1.0ns、CTS目标0.75ns。
- CTS后、专门hold优化前解除这些padding/blockage，给delay/buffer提供合法位置。
- hold目标为0.20ns，禁止为了修hold恶化setup TNS；布线后再次联合检查四角。
- Bond PAD的M5/M6 keepout在详细布线前加入，避免事后为WB检查大范围重布。

对应维护文件：`reserve_timing_space.tcl`、`release_timing_space.tcl`、`mcmm_bond_guards.tcl`与各阶段Tcl。它们是放置/路由约束，不增加RTL寄存器或改变计算规模。已有独立工作区是冻结快照，不会被主项目模板修改自动覆盖。

## 旧检查点诊断

`add_views_to_tt_checkpoint.tcl`仅用于给尚未包含这些视图的TT检查点添加匹配PVT视图。调用者须设置`run_root`；只source一次，重复创建同名对象会报错。添加视图只是诊断，不能把旧TT网表/布局当作已经完成多角优化的新设计。

对最终结果必须逐视图查看所有路径，而不是只看默认TT或只看reg2reg。目标是setup/hold WNS非负、TNS=0、违规路径0，并保留放置、DRC/PG/天线及功能回归。任何物理修复后的新GDS都要重新做相应签核，原严格LVS/ERC残项不能因时序修复而自动豁免。

逐角验收脚本（缺失视图或空报告会失败，返回非零）：

```bash
python3.12 npu/eda/tsmc180/mcmm/collect_timing.py \
  --run ../eda-runs/YOUR_RUN --out ../eda-runs/YOUR_RUN/mcmm_timing.json
```

它要求`final_setup`与`final_hold`均包含四角的`*all*.tarpt.gz`，并检查整体WNS、TNS和违规路径数。旧版SS的reg2reg hold是+0.141ns，但外部TDI输入路径为−0.182ns，因此不能只检查reg2reg。

本轮实际迭代、最终验收及覆盖限制见[修复记录](../../../reports/asic_mcmm_20261126/README.md)。布线命令完成不等于该候选通过。

## 本轮定点ECO的复现边界

`recipes/`保存实际使用的后处理步骤，**仅适用于本轮冻结SS综合网表和检查点**；实例名由Genus映射决定，不能直接用于任意新RTL。脚本由`run_fullchip.py --stage-script`复制进运行目录的`scripts/`后执行。库/输入哈希、每步执行脚本及日志位于运行目录，不能把一次命令完成视为验收通过。

在本轮`13_finished`仍是datafix1失败候选的起点上，按顺序执行：

1. `quant_pinned.tcl` → `26_quant_pinned_drive`
2. `quant_carry.tcl` → `27_quant_carry_drive`
3. `quant_sum.tcl` → `28_quant_sum_drive`
4. `cnn_tail.tcl` → `29_cnn_tail_drive`
5. `cnn_input.tcl` → `30_cnn_input_drive`
6. `physical_clean.tcl` → `31_physical_clean`
7. `low_layer_clean.tcl` → `32_low_layer_clean`
8. `detail_clean.tcl` → `33_detail_clean_clean`（保留实际检查点名称）
9. `pg_inner.tcl` → `37_pg_inner_clean`
10. `final_verify.tcl` → 初次四角通过的`40_mcmm_final`；执行`export_mcmm_final.tcl`。此候选Calibre发现1处M2.S.2，属于中间检查点。
11. `io_guard.tcl` → `42_io_guard_clean`：顶侧VSSIO的M2宽金属间距避让，只重布Quant biased[63]网；信号ECO对VDD/VSS设置`-skip_routing true`，保留已收敛电源网，不再`editTrim`破坏landing补丁。
12. `final_verify_io.tcl` → 最终`43_mcmm_final`并更新常规`13_finished`；以`export_mcmm_final_r2.tcl`重新导出。后者使用8CPU生成逐角SDF。

步骤7使用每网`setAttribute ... -top_preferred_routing_layer 4 -bottom_preferred_routing_layer 2 -preferred_routing_layer_effort hard`。二极管通过M5连接不能保护M4刻蚀，不能只看“有二极管”就认为天线已修复。步骤8按已报告的M5电源环边缘修复M3 landing；步骤9只连接顶部两颗VDD PAD的内侧M2端口，区域上界1920µm，避免误接外侧bond-pad金属并穿过IO blockage。失败的M2/M3固定孤岛补丁未纳入复现步骤。

已有最终`13_finished`不能反向当作步骤1起点。本轮旧失败候选保存在`attempts/before-final-mcmm-promotion`和`attempts/before-quant-drive`，`postroute_no_skew.tcl`是datafix1的脚本记录，需原始r1检查点和`FLOW_RESUME_FINISHED=1`，不是从最终版无条件重跑。新综合后应先按通用MCMM流程运行，再按实际新路径分析ECO。

最终Lab5的收集命令（显式保留原始DRC、课程排除项、严格LVS与ERC，不会把命令完成当作正式签核通过）：

```bash
python3.12 npu/eda/tsmc180/mcmm/collect_signoff.py \
  --run ../eda-runs/20261126-ss-mcmm-lab5-r2 \
  --out ../eda-runs/20261126-ss-mcmm-lab5-r2/outputs/signoff_validation.json
```
