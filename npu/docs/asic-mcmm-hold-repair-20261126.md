# mynpu 多工艺角时序修复报告

本文的修复后数据取自扩大 core 版本的最终检查点 `43_mcmm_final`。其 core 边界为 `{122.08 121.52 1827.68 1827.68}` µm。表中的“修复前”列用于基线比较。原 core、4 µm 电源环的独立运行见[原边界后端实录](asic-reference-core-walkthrough.md)。

日期：2026-11-26。输入版本：`2d674be`。本报告解释本次实际采用的修复方法；逐角原始报告、源码与库哈希、功能回归和Calibre结果见[验收证据](../reports/asic_mcmm_20261126/README.md)。

## 1. 修复结果与设计边界

本次将原先仅在TT角勉强满足hold的实现，改为四个匹配PVT角共同收敛。最终保持系统时钟20ns／50MHz、JTAG时钟100ns、1.95×1.95mm die和9个信号PAD；70份RTL输入哈希不变，没有减少计算能力、添加流水级或使用锁存器。

| 工艺角 | 修复前setup/ns | 修复后setup/ns | 修复前hold/ns | 修复后hold/ns |
| --- | ---: | ---: | ---: | ---: |
| SS，1.62V，125℃ | −12.243 | +0.043 | −0.182 | +0.212 |
| TT，1.8V，25℃ | +0.457 | +5.866 | +0.020 | +0.283 |
| FF，1.98V，0℃ | +6.171 | +7.071 | −0.049 | +0.216 |
| FF，1.98V，−40℃ | +6.637 | +7.202 | −0.055 | +0.200 |

最终四角setup/hold均为TNS=0、违规路径数=0。表中统计全部路径，包含外部输入和门控检查，不仅是寄存器到寄存器路径。[机器验收记录](../reports/asic_mcmm_20261126/mcmm_timing.json)保留报告哈希。

核心非filler单元加两块SRAM面积由2.634323mm²增加到**2.758964mm²，约增加4.73%**。增加的面积用于跨角映射、延迟修复和驱动调整，芯片外形未扩大。该口径不包含IO和core filler，不能直接当作die面积。

### SF 与 FS 的覆盖范围

SF、FS 均未执行整芯片 STA，setup 和 hold 裕量未知。工艺包的 Spectre 文件 `PDK/models/spectre/cor_std_mos.scs` 提供 `section sf` 和 `section fs`，可以用于晶体管级仿真。在本项目标准单元、IO 和 SRAM 的数字时序库中未找到配套的 SF/FS Liberty 组合。尤其是 RA1SHD_2048x32M8 只提供 TT、SS 和三个温度点的 FF 模型。当前四个分析视图见[整芯片 MMMC 配置](../eda/tsmc180/fullchip/chip_mmmc.tcl)。

混合角让 NMOS 和 PMOS 的速度向相反方向偏移，可能改变上升沿与下降沿的相对延迟。已有 SS/FF 结果不足以确定混合角的最差路径。取得对应电压、温度的标准单元、IO 和 SRAM Liberty 后，可在最终布线检查点上增加两个视图，分别复查 setup 与 hold。

### 从最终报告复核两条关键路径

在 SS 125℃，最紧的 setup 路径从 Stream 命令寄存器 `count_m1[0]` 出发，终止于 XBAR 的 RF 读回寄存器 `gather_data_o_reg[7][11]/D`。数据在 21.739 ns 到达，要求在 21.782 ns 前到达，两者相减得到 **+0.043 ns**。这说明加强 Quant 和 CNN 的慢门之后，限制系统频率的路径已转移到 Stream 至 XBAR。[SS setup 原始路径](../reports/asic_mcmm_20261126/final_setup/func_ss_io/mynpu_asic_top_postRoute_all.tarpt.gz)

在 FF −40℃，排在首位的 hold 路径是 CPU 取指预取控制器 `trans_addr_q_reg[20]` 从 Q 回到自身 D 的反馈路径。数据最早在 1.442 ns 到达，保持检查要求晚于 1.242 ns，差值为 **+0.200 ns**。报告的要求时间已经计入 0.200 ns 的 hold uncertainty，因此这里的 +0.200 ns 是计入不确定度后仍剩下的裕量。[FF −40℃ hold 原始路径](../reports/asic_mcmm_20261126/final_hold/func_ffm40_io/mynpu_asic_top_postRoute_all_hold.tarpt.gz)

## 2. 为什么旧实现会跨角违例

![SS 输入路径的起点、终点与负裕量](images/mcmm-repair-evidence/baseline.png)

图中为原始运行报告的终端截图。SS 输入路径的起点、终点与负裕量。

本步执行脚本 `mcmm_baseline.tcl` 的关键命令如下。

```tcl
restoreDesign $out/checkpoints/13_wb_fixed.enc.dat mynpu_asic_top
source $run_root/scripts/mcmm_views.tcl
timeDesign -postRoute -expandedViews -numPaths 30 -outDir $run_root/mcmm/baseline_setup
timeDesign -postRoute -hold -expandedViews -numPaths 30 -outDir $run_root/mcmm/baseline_hold
```


旧版TT hold只有20ps余量，无法代表其他角。工艺、电压、温度变化会同时改变数据路径和时钟路径的延迟；hold取决于数据最早到达时间相对捕获时钟的位置，不是只由数据逻辑快慢决定。因此，不能简单认为“SS只查setup，FF只查hold”。

本次旧布局的最差SS hold实际来自`td_i → DTM dr_q[40]/D`，为−0.182ns；若只看SS的reg2reg路径，会看到+0.141ns，漏掉外部输入违例。修复前必须先扩大检查范围，再决定在哪条路径增加延迟。

增加数据路径延迟通常能改善hold，却可能恶化setup；加强驱动可以改善setup，又可能让短路径更快。因此，本次要求同一候选同时通过四角setup和hold。单纯降低工作频率不能解决同边沿hold问题。

## 3. 为什么没有直接在旧布局继续插buffer

![旧布局中 hold 优化器报告的受阻原因](images/mcmm-repair-evidence/eco.png)

图中为原始运行报告的终端截图。旧布局中 hold 优化器报告的受阻原因。

本步执行脚本 `mcmm_eco.tcl` 的关键命令如下。

```tcl
setOptMode -maxDensity 0.97 -setupTargetSlack 0.15 -holdTargetSlack 0.10 -fixHoldAllowSetupTnsDegrade false -verbose true
optDesign -postRoute -setup -expandedViews -outDir $run_root/mcmm/eco_setup_opt
optDesign -postRoute -hold -expandedViews -outDir $run_root/mcmm/eco_hold_opt
timeDesign -postRoute -expandedViews -numPaths 30 -outDir $run_root/mcmm/eco_setup
timeDesign -postRoute -hold -expandedViews -numPaths 30 -outDir $run_root/mcmm/eco_hold
```


首先尝试了旧布局上的跨角ECO，但结果仍为SS setup −4.573ns、最快角hold −0.037ns。以0.10ns hold优化目标计，有1175条网未达到目标：

| 受阻原因 | 网络数量 | 含义 |
| --- | ---: | --- |
| 缺少合法放置位置 | 956 | 需要插入的单元在合适位置放不下 |
| 局部布线拥挤 | 194 | 即使有site，也难以完成合规连接 |
| setup保护限制 | 25 | 再增加延迟会损害慢角setup |

这些是未达到优化目标的网络数，不能全部等同于负slack路径数。结果说明，问题同时涉及网表映射、局部空间和布线，继续在原布局塞延迟单元难以收敛。

## 4. 从综合和布局阶段恢复修复空间

### 4.1 使用SS重新映射

![SS 综合在 20 ns 报告时钟下的结果，Genus 此处时间单位为 ps](images/mcmm-repair-evidence/genus.png)

图中为原始运行报告的终端截图。SS 综合在 20 ns 报告时钟下的结果，Genus 此处时间单位为 ps。

本步执行脚本 `synth.tcl` 的关键命令如下。

```tcl
read_libs {/home/almalinux/tsmc180/tcb018gbwp7t_290a/TSMCHOME/digital/Front_End/timing_power_noise/NLDM/tcb018gbwp7t_270a/tcb018gbwp7twc.lib /home/s2400012841/chip-fullstack-2026/soc_cv32e40p_template_pnr-stu/src/macro/RA1SHD_2048x32M8/RA1SHD_2048x32M8_ss_1p62_125C_syn.lib}
set_db syn_generic_effort high
set_db syn_map_effort high
set_db syn_opt_effort high
syn_generic
syn_map
syn_opt
```


核心改用匹配的SS标准单元和SRAM模型综合，Genus采用high effort、时钟门控、18ns综合目标，最终仍按20ns报告。18ns用于推动映射优化，没有把最终系统时钟改为18ns。

新核心综合面积为2.621523mm²，20ns下SS综合setup为+2.0003ns。该值只是综合阶段结果；经过CTS、布线和寄生提取后必须重新检查，不能直接作为最终时序结论。

### 4.2 历史紧凑版实验采用的 core 边界

![两种 floorplan 的实测 core 和宏坐标](images/mcmm-repair-evidence/geometry.png)

图中为原始运行报告的终端截图。两种 floorplan 的实测 core 和宏坐标。

本步执行脚本 `01-ref1-executed.tcl` 的关键命令如下。

```tcl
set core_box {130.48 129.36 1819.84 1819.84}
floorPlan -site core7T -b [concat {0 0 1950 1950 0 0 1950 1950} $core_box] -noSnapToGrid
lassign $core_box lx by rx ty
```


在同一1950µm die内，将core box从：

```text
旧：{130.48 129.36 1819.84 1819.84}
新：{122.08 121.52 1827.68 1827.68}
```

增加约0.054197mm²可用core区域。宏尺寸和9信号PAD方案保留。core向外扩展后，电源边界和靠近IO的信号线必须重新检查，本次后续确实发现并修复了相关几何问题。

按最终 DEF 的 IO 单元外框，左、下侧内缘在 115µm，右、上侧在 1835µm。按左、下、右、上的顺序，core 边界至 IO 内缘的距离从 **15.48 / 14.36 / 15.16 / 15.16µm** 缩至 **7.08 / 6.52 / 7.32 / 7.32µm**。这些数值是两个几何边界的距离。电源环、过孔包围金属和 PAD 引出线还会占用这段空间，各层实际余量需按金属边缘量取。[最终 DEF 的 IO 外框审计](../reports/asic_mcmm_20261126/io_audit.json)

本次实现确实遇到 PAD 至电源环的连接问题，以及顶部 VSSIO 宽 M2 与信号线的间距违例。最终检查验证了修复后的这份版图。现有记录没有给出工艺方认可的最小外围通道预算或 EM/IR 验证，也没有用同一套四角优化在旧边界做受控对照。因而应把紧凑边界作为本次已测的面积取舍，单独评估其投片余量。

### 4.3 预留局部容量，而不是只降低一个全局密度参数

![局部预留区域及施加实例间距的数量](images/mcmm-repair-evidence/reserve.png)

图中为原始运行报告的终端截图。局部预留区域及施加实例间距的数量。


实际采用三种措施：

- 全局放置密度目标从0.98降至0.94；优化最大密度设为0.97。
- 分散设置12块80×80µm的partial blockage，区域最大放置密度为70%；两SRAM之间的Debug区域`{240 850 550 1180}`另设50%密度限制。
- 对Debug、XBAR stream返回寄存器、CNN活动配置、Quant寄存器及Matrix/Vector队列等短路径端点族加右侧4site padding，实际覆盖3791个实例。

关键命令摘录如下，完整循环在[预留空间脚本](../eda/tsmc180/fullchip/reserve_timing_space.tcl)：

```tcl
setPlaceMode -place_global_max_density 0.94
setPlaceMode -place_detail_honor_inst_pad true
createPlaceBlockage -name MCMM_DEBUG_RESERVE \
    -type partial -density 50 -box {240 850 550 1180}
# 对筛选出的每个实例执行：
specifyInstPad $inst -right 4
```

`-density 50`表示允许最多50%放置密度，不是完全禁止放置。padding要求放置器在端点旁留出site，减少后续插延迟单元时的大范围挪动。只有总空白面积够、但短路径端点周围没有位置，仍然修不好hold。

CTS完成、专门修hold之前，执行[释放脚本](../eda/tsmc180/fullchip/release_timing_space.tcl)，删除这些partial blockage和实例padding，让延迟单元使用预留容量。最终插入filler后显示的高密度，不代表布局阶段没有留过修复空间。

## 5. 四角联合CTS与hold修复

![CTS 后释放空间并插入延迟单元](images/mcmm-repair-evidence/cts.png)

图中为原始运行报告的终端截图。CTS 后释放空间并插入延迟单元。


每个PVT都使用相互匹配的标准单元、SRAM和IO库。四角同时参与setup与hold，SS作为setup首视图，FF−40作为hold首视图：

```tcl
set_analysis_view \
    -setup {func_ss_io func_tt_io func_ff0_io func_ffm40_io} \
    -hold  {func_ffm40_io func_ff0_io func_tt_io func_ss_io}
setAnalysisMode -analysisType onChipVariation -cppr both
```

首视图的选择不代表只分析该角。完整定义在[MMMC脚本](../eda/tsmc180/fullchip/chip_mmmc.tcl)。CPPR用于去除公共时钟路径的重复悲观量，但该设置本身不等于具备AOCV/POCV统计模型。

CTS以SS为主要延迟角，目标skew为0.10ns；preCTS setup优化目标为1.0ns，CTS阶段为0.75ns。保持原有CTS后setup uncertainty 0.47ns、hold uncertainty 0.20ns，没有通过放宽约束消除违例。

释放预留空间后，使用：

```tcl
setOptMode -maxDensity 0.97 -holdTargetSlack 0.20 \
    -fixHoldAllowSetupTnsDegrade false
optDesign -postCTS -hold -expandedViews \
    -outDir $out/reports/postCTS_holdFix
```

`-holdTargetSlack 0.20`要求优化器争取200ps余量；`-fixHoldAllowSetupTnsDegrade false`限制其为了hold而恶化setup TNS，不能代替最终STA验收。该轮postCTS hold修复增加5760个单元，实际最差hold达到+0.065ns；没有完全达到目标，也说明布线后还需要继续联合收敛。

## 6. 布线后为何还要定点修setup

![Quant 和 CNN 驱动调整后各检查点的全路径 setup 裕量](images/mcmm-repair-evidence/eco_setup.png)

图中为原始运行报告的终端截图。Quant 和 CNN 驱动调整后各检查点的全路径 setup 裕量。


预留空间解决了延迟单元“放在哪里”的问题，不能保证所有慢角长路径自动收敛。首轮PNR仍有SS setup −0.110ns、最快角hold −0.008ns；后续自动优化和重布还出现过更差候选，均保留为失败记录。

最终在改进后的布局上，保留CTS已有时钟结果，关闭新增postroute useful-skew优化，集中修数据路径：

```tcl
setOptMode -usefulSkewPostRoute false
```

根据重新提取后的实际关键路径，逐步加强Quant乘法网络中的全加器及末端门，再处理CNN MAC路径。不是给整个模块统一升驱动，也没有增加流水级。局部迭代的SS setup结果如下：

| 检查点 | 主要修改 | SS setup/ns |
| --- | --- | ---: |
| 26 | 两个Quant全加器升级并限制放置位置 | −1.084 |
| 27 | 加强后续Quant carry及相关驱动 | −0.352 |
| 28 | 加强Quant sum路径 | −0.168 |
| 29 | 加强CNN末端全加器 | −0.114 |
| 30 | 加强CNN输入侧相关门与全加器 | +0.043 |

这里有一个重要的失败教训：较强驱动单元更宽，直接让合法化器自由移动，曾把一个升级后的Quant全加器挪到约597.5µm之外，SS setup反而降到−3.675ns。

修复方法是按原行搜索附近合法site，避开固定WELLTAP和已固定单元，再推开少量邻居。一个全加器向左移动3.36µm扩宽，保留原右边界；先通过`checkPlace`，再允许布线。没有删除well tap来腾位置。

单元替换也检查逻辑功能：FA1D0与FA1D2的carry/sum函数相同；MAOI22不同驱动的表达式形式不同，但16种输入组合真值相同。[函数核对记录](../reports/asic_mcmm_20261126/drive_cell_function_check.json)与JTAG门级回归共同提供功能证据，不冒充完整形式等价验证。

## 7. 时序通过之后的物理修复

30号候选首次四角时序全部通过，但仍有DRC和天线问题，不能直接交付。后续处理如下：

| 问题 | 具体修法 | 验证方法 |
| --- | --- | --- |
| core边界VDD VIA12阵列重叠，37条原生DRC | 仅删除被同网较大阵列在上下两层完全包含的冗余小阵列；保留电源线和主阵列 | 原生DRC与PG连通性重查 |
| RF区信号短路、间距 | 对具体低扇出网络删除物理布线后重布，不删除逻辑网络 | DRC、信号连通性、四角STA |
| 加了二极管仍有M4天线 | 二极管经M5连接不能保护M4刻蚀；将相关网络约束在M2–M4，effort hard后重布 | 原生与Calibre天线检查 |
| 电源环边缘landing和顶部VDD PAD连接 | 按实际悬空报告、同网M5 RING边缘校验补小面积landing；局部`sroute`仅接内侧PAD端口，区域上界1920µm | PG连通性、DRC与LVS |
| 信号ECO扰动已修好的电源连接 | 对VDD/VSS设置`-skip_routing true`，后续局部信号ECO不再额外`editTrim` | PG检查仍为0 |

曾尝试把PAD连接区域扩大到y=1950µm，但会将外侧bond-pad几何纳入并产生IO blockage短路，故回到内侧端口范围。也试过额外固定M2/M3补丁，产生孤岛后放弃。这些失败方案没有纳入最终候选。

### Calibre发现的最后一条M2.S.2

![相同 M2.S.2 规则在两版 postDummy GDS 上的计数](images/mcmm-repair-evidence/calibre.png)

图中为原始运行报告的终端截图。相同 M2.S.2 规则在两版 postDummy GDS 上的计数。


40号候选已通过四角时序和原生DRC，但Calibre发现一条新增宽M2金属间距违例：Quant `biased[63]`网络靠近顶部`PVSS2CDG`的宽M2电源轨，约0.53µm的间距小于0.6µm要求。位置约为x=1400.979–1401.821µm、y=1834.470–1835.000µm。LEF抽象没有完整体现该GDS宽金属规则的影响。

在顶部VSSIO下方增加0.8µm的M2避让区，仅重布这条信号网：

```tcl
createRouteBlk -name MCMM_IO_M2_WIDE_GUARD \
    -layer METAL2 -box {1350 1834.2 1410 1835.0}
setAttribute -net VDD -skip_routing true
setAttribute -net VSS -skip_routing true
# 删除指定信号网的旧物理布线后：
ecoRoute -target
```

42号候选再次通过原生物理检查和四角STA，独立复验后保存为43号最终检查点。重新导出GDS并完整重跑Lab5，M2.S.2从1降到0，四角时序数值保持不变。没有用删除规则或修改PDK的方法隐藏该问题。

## 8. 最终如何验收

![布局后 JTAG 功能检查及 Calibre 天线和焊盘检查](images/mcmm-repair-evidence/final.png)

图中为原始运行报告的终端截图。布局后 JTAG 功能检查及 Calibre 天线和焊盘检查。

本步执行脚本 `final_verify_io.tcl` 的关键命令如下。

```tcl
restoreDesign $out/checkpoints/42_io_guard_clean.enc.dat mynpu_asic_top
checkPlace $out/reports/13_final_place.rpt -ignoreOutOfCore
verify_drc -check_only default -limit 100000 -report $out/reports/13_final_drc.rpt
verifyConnectivity -type regular -error 100000 -report $out/reports/13_final_signal.rpt
verifyConnectivity -type special -net {VDD VSS} -allPGPinPort -error 100000 -report $out/reports/13_final_pg.rpt
verifyProcessAntenna -report $out/reports/13_final_antenna.rpt
extractRC
timeDesign -postRoute -expandedViews -numPaths 100 -outDir $out/reports/final_setup
timeDesign -postRoute -hold -expandedViews -numPaths 100 -outDir $out/reports/final_hold
```


| 检查 | 本轮结果 | 解释 |
| --- | --- | --- |
| 四角setup/hold | 全部非负，TNS=0、违规路径0 | 最小setup +0.043ns，最小hold +0.200ns |
| 原生DRC／核心PG／天线 | 0／0／0 | 原生IO电源轨两项无外部布线提示另行保留与审查 |
| JTAG布局后网表回归 | 34项通过 | 包含SBA下载、SRAM/RF、CPU调试与MNIST；零延迟、未加SDF |
| 四角SDC/SPEF/SDF及GDS/DEF/网表 | 导出完整性审计通过 | 导出SDF不等于执行过SDF回标仿真 |
| Calibre课程排除项之外DRC | 0 | DRM/ESD/MOM/LUP原始非零项保留 |
| Calibre天线／WB | 0／0 | 来自最终新GDS |
| 教学LVS | CORRECT | 保留605条属性检查，PR电阻容差3.48% |
| 严格LVS／ERC | 51项IO电阻参数差异／7项、展开977项 | 仍需复核，不属于正式签核全部通过 |

本次没有放宽时钟、不确定度，或新增false path掩盖违例。最终最小hold为200ps，但SS setup只有43ps余量；可用RC模型仍只有typical captable，尚未覆盖qualified RCmin/RCmax、AOCV/POCV、postDummy PEX/STA及EM/IR，因此结论限定于现有四个匹配PVT模型。

## 9. 文件与复现入口

- [原始报告与机器验收](../reports/asic_mcmm_20261126/README.md)：包含四角路径报告、面积、库哈希、JTAG及Calibre证据。
- [流程和定点ECO复现说明](../eda/tsmc180/mcmm/README.md)：区分通用流程模板与只适用于本轮冻结网表实例名的ECO脚本。
- 最终运行：`/home/s2400012841/chip-fullstack-2026/eda-runs/20261126-ss-mcmm-margin-pnr`。
- 最终检查点：`mynpu/pnr/checkpoints/43_mcmm_final.enc.dat`；常规`13_finished`同步更新。
- 最终导出：该运行的`mynpu/pnr/outputs/final/`；最终新GDS检查位于`20261126-ss-mcmm-lab5-r2`。

```tcl
restoreDesign {/home/s2400012841/chip-fullstack-2026/eda-runs/20261126-ss-mcmm-margin-pnr/mynpu/pnr/checkpoints/43_mcmm_final.enc.dat} mynpu_asic_top
```

复用这次经验时，应保留“匹配多角模型 → SS映射 → 局部预留空间 → 四角CTS/hold优化 → 实际寄生下定点修复 → 新GDS复验”的顺序。重新综合后的实例名和关键路径可能改变，不能直接套用本次单元列表并宣称已收敛。

## 附录　历史紧凑版的 Innovus 检查点

这些视图对应正文的历史修复过程。原边界重跑的图片见文首链接。全芯片截图适合比较宏、标准单元和走线的分布。单个缓冲器和间距修复的效果请结合正文中的路径报告及 DRC 记录判断。

每张图都用下列 Tcl 从相应数据库导出。

```tcl
restoreDesign $env(SNAP_DB) mynpu_asic_top
win
fit
redraw
update
puts [dbGet top.fPlan.coreBox]
dumpToGIF $env(SNAP_FILE)
```

### 固定 SRAM 与 PAD 环

检查点 `03_io_floorplan`。

![固定 SRAM 与 PAD 环](images/mcmm-repair-evidence/03_io_floorplan.gif)

### 放置标准单元并插入 tie cell

检查点 `08_post_tie`。

![放置标准单元并插入 tie cell](images/mcmm-repair-evidence/08_post_tie.gif)

### 建立时钟树

检查点 `10_post_cts`。

![建立时钟树](images/mcmm-repair-evidence/10_post_cts.gif)

### 布线前修复短路径

检查点 `11_pre_route`。

![布线前修复短路径](images/mcmm-repair-evidence/11_pre_route.gif)

### 完成详细布线

检查点 `12_routed`。

![完成详细布线](images/mcmm-repair-evidence/12_routed.gif)

### 调整 CNN 输入路径驱动

检查点 `30_cnn_input_drive`。

![调整 CNN 输入路径驱动](images/mcmm-repair-evidence/30_cnn_input_drive.gif)

### 清理内部电源连接

检查点 `37_pg_inner_clean`。

![清理内部电源连接](images/mcmm-repair-evidence/37_pg_inner_clean.gif)

### 完成历史版最终 ECO 与复查

检查点 `43_mcmm_final`。

![完成历史版最终 ECO 与复查](images/mcmm-repair-evidence/43_mcmm_final.gif)

原边界复跑的拥塞分析见[原 core 的 ECO 记录](asic-reference-core-route-eco.md)。
