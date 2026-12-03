# 四PVT时序修复记录（2026-11-26）

修复方法、关键Tcl命令和失败方案分析见[多工艺角时序修复报告](../../docs/asic-mcmm-hold-repair-20261126.md)。

本轮修复以HEAD `2d674be` 的70个RTL源文件为输入，保留50MHz / 20ns系统时钟、100ns JTAG、9信号PAD和1950µm die。没有减少计算能力、添加流水级或改用锁存器。最终时序检查点`43_mcmm_final`已独立重新提取并复验四角，原生DRC/PG/天线均通过；JTAG门级34项功能检查已通过；逐角导出、JTAG门级回归及新Lab5复跑均已完成；课程排除项之外DRC为0，严格LVS/ERC残项保留。

## 最终四角结果

系统时钟20ns、JTAG时钟100ns。以下是全部路径的最差slack，包括外部输入、门控检查，非仅reg2reg：

| PVT | setup WNS/ns | hold WNS/ns | setup/hold TNS | 违规路径 |
| --- | ---: | ---: | ---: | ---: |
| SS125 | +0.043 | +0.212 | 0 / 0 | 0 / 0 |
| TT25 | +5.866 | +0.283 | 0 / 0 | 0 / 0 |
| FF0 | +7.071 | +0.216 | 0 / 0 | 0 / 0 |
| FF−40 | +7.202 | +0.200 | 0 / 0 | 0 / 0 |

[逐角机器验收](mcmm_timing.json)、[最终DRC](13_final_drc.rpt)、[核心PG](13_final_pg.rpt)、[天线](13_final_antenna.rpt)。几何检查：原生DRC 0、核心PG 0、天线0；常规连通性仅保留库原生VDDPST/VSSPST无外部布线两项提示，需结合IO packing与GDS LVS检查，不能称整个芯片连接已获foundry签核。放置检查37项为原有PAD/bond-window有意重叠，核心标准单元重叠/未放置为0，IO几何另审。

最终非filler核心+两SRAM为**2.758964046mm²**，其中标准单元**1.956076864mm²**、两SRAM **0.802887182mm²**。die仍**1.95×1.95mm**。SS setup只剩43ps，虽非负，仍不是宽裕设计，后续更换RC模型需重新收敛。

## 问题与迭代

旧TT布线检查点在四个实际匹配的标准单元/SRAM/IO工艺角下重新提取。以下为各角全部路径（包括外部输入与门控检查）的最差值：

| 视图 | 原布局setup/ns | 原布局hold/ns |
| --- | ---: | ---: |
| TT25 | +0.457 | +0.020 |
| SS125 | -12.243 | -0.182 |
| FF0 | +6.171 | -0.049 |
| FF−40 | +6.637 | -0.055 |

SS hold的最差旧路径是`td_i → DTM dr_q[40]/D`，只查看reg2reg会误以为SS hold有+0.141ns，漏掉输入路径−0.182ns。

直接在原布局修复失败：SS setup仍−4.573ns，最快角hold仍−0.037ns。以0.10ns hold目标计，1175条网未达到目标，其中956条受合法位置限制、194条受布线拥挤限制、25条受setup保护限制。因此不能只在TT版图继续塞buffer。

1. 使用SS125标准单元与SRAM重新映射核心，Genus effort high、门控、18ns综合目标，20ns报告。最终综合面积2.621522573mm²，20ns SS setup +2.0003ns。核心门级JTAG 34项与MNIST 12项校验通过，均由JTAG加载，不用Host；这是零延迟功能验证，不是SDF时序仿真。
2. 四角均参与setup/hold、CPPR both。core box从`{130.48 129.36 1819.84 1819.84}`调整为`{122.08 121.52 1827.68 1827.68}`，die和宏大小不变，增加约0.054197mm²可用core区域。
3. 局部密度目标从0.98降至0.94；设置12块80×80µm、最大70%密度的partial blockage；首轮对2589个短路径端点族实例保留右侧4site。CTS后释放，供hold单元合法化。
4. 以SS作为CTS主角，四角共同优化。首轮完整PNR后，SS setup −0.110ns、最快角hold −0.008ns，尚未通过。实际失败报告与初始导出均归档，不能因8个命令阶段完成而称时序通过。
5. 第一轮定点ECO：加强103个慢路径末端XBAR门驱动，在36条低余量JTAG短路径插入DEL0。setup违例从21条降至4条，hold从21条降至3条；但仍有176条局部布线DRC和20个天线违规pin，不能验收。
6. 对剩余Debug慢路径再调整12个门驱动，并对70条低裕量Debug路径插入DEL0；改为全局重布信号线，保留电源网与CLOCK-use布线，之后重新检查。多sink网不能用`ecoAddRepeater -relativeDistToSink`，改用查询到的实际端点位置`-loc`；查询`dbGet .name/.pt`返回Tcl列表，含方括号名称需要取列表元素后再比较。
7. 另开`20261126-ss-mcmm-margin-pnr`从布局阶段改进：在两SRAM之间Debug区域`{240 850 550 1180}`加入50% partial blockage；padding增加Debug及XBAR stream返回寄存器，总计3791个实例；preCTS setup目标1.0ns、CTS目标0.75ns、hold目标0.20ns。布局达到1ns setup目标；postCTS hold插入5760个单元，最差hold从负值提升到+0.065ns，但布线后仍须联合修复。
8. 布线后仅依赖全局优化仍不能收敛；关闭新增postroute useful skew，保留CTS已有skew，并以1ns setup guard修复数据路径。随后只对实际慢路径的Quant/CNN全加器及少量末端门提升驱动，不添加流水级、不改算术。FA1D0/D2的A/B/CI→CO/S函数相同；其他门检查函数，MAOI22的两种DeMorgan表达做全部16种输入真值对比。
9. 为避免ECO合法化将强驱动单元推到数百微米外，按原行搜索合法site，避开固定WELLTAP，固定升级单元后推开邻居。一个Quant全加器需向左3.36µm扩宽，保留原右边界。无合法化检查通过就停止，不带重叠继续布线。
10. 四角首次同时通过的30号候选：setup SS +0.043ns、TT +5.866ns、FF0 +7.071ns、FF−40 +7.202ns；hold分别+0.212/+0.283/+0.216/+0.200ns。其后继续清理物理问题，不能把这个尚有DRC/天线的候选直接当最终交付。

## 几何修复

compact core导致下边界两组同网VDD VIA12阵列重叠，37条原生DRC。旧脚本只处理cut数严格更多的包含关系；这次两组都19cut、金属包围面积不同。扩展为“相同cut数且两层包围均完全包含、总面积严格更大”的情况，只删冗余小阵列，保留大阵列及所有电源线。独立副本验证删除1组阵列后37→0，最终候选也重新执行并通过原生检查。

### 后续物理清理

- RF区少量M5间距/短路采用对具体低扇出信号网删除物理布线再重布；保留逻辑网络、时钟和电源，不做全芯片盲目重布。
- 添加天线二极管后仍有M4天线：二极管通过M5连接，对M4刻蚀无效。给两条实际违规网设置M2–M4 preferred routing、effort hard，重布后天线归零，再以`ecoRoute -fix_drc`清除剩余M4信号短路。
- 此次局部ECO后，电源环边缘M3 landing有悬空，按报告坐标及已有同网M5 RING边缘几何校验后补0.56×0.56µm同层金属。仍有顶部两颗VDD PAD内侧端口的断开，以局部`sroute`重新连接。
- `sroute`区域若扩到y=1950，会把IO的外侧bond-pad几何也纳入，产生IO blockage短路；将上界恢复为原电源规划使用的1920µm，仅接内侧端口。37号候选已达到原生DRC 0、PG 0、天线0，四角时序保持上表正值。
- Calibre在40号候选发现一条新增M2.S.2，位于x=1400.979–1401.821µm、y=1834.470–1835.000µm：Quant biased[63]网到PVSS2CDG宽M2电源轨的距离不足0.6µm。增加顶侧VSSIO下方0.8µm的M2避让区，仅重布这条网。信号ECO必须跳过VDD/VSS，避免再次修剪已连接的电源landing。42号候选原生DRC/PG/天线与四角时序再次通过，独立复验保存为43号最终检查点；新GDS重新执行完整Lab5，M2.S.2归零，课程排除项之外DRC为0。40号及其Calibre报告仅作为失败历史保留。
- 尝试过额外M2/M3固定补丁，但会产生孤岛，已放弃；这些失败脚本和日志留在服务端，不纳入最终复现步骤。

## 模型覆盖与限制

| 视图 | 核心/SRAM | IO |
| --- | --- | --- |
| SS125 | 1.62V / 125°C | 3.0V / 125°C |
| TT25 | 1.8V / 25°C | 3.3V / 25°C |
| FF0 | 1.98V / 0°C | 3.6V / 0°C |
| FF−40 | 1.98V / −40°C | 3.6V / −40°C |

12个实际Liberty文件均记录哈希。现有模型只有typical captable，本轮按各角温度提取；这不等于qualified RCmin/RCmax、AOCV/POCV或EM/IR签核。没有匹配SRAM/IO的其他温压角不冒充已覆盖。setup/hold不确定度未放宽，也没有用false path屏蔽违例。

## 候选的面积与验证

最终43号非filler核心单元+两SRAM面积为2.758964046mm²（标准单元1.956076864mm²，SRAM 0.802887182mm²）；旧版本同口径为2.634322785mm²，约增加4.73%。IO和filler另列，不能将有重叠的几何矩形面积简单相加为die利用率。die仍1.95×1.95mm。上述为最终候选重新采集的数值。70/70源文件哈希与旧功能基线一致。

布局后完整9-PAD网表的[JTAG回归](gate_jtag_result.json)通过34项检查：覆盖SBA跨两bank/RF、复位、CPU暂停/恢复/单步及JTAG下载后MNIST十个logits。没有Host旁路。运行使用零延迟、未加SDF；[原始日志](gate_jtag_run.rpt)保留t=0的IO模型BUS CONFLICT诊断（旧布局也有同类初始化诊断），后续功能检查通过，不能称日志完全无ERROR。SS综合核心另有34项JTAG、12项MNIST校验，扣除JTAG输入搬运244,608周期后elapsed为21,728周期；含输入搬运到分类为266,336周期（不同统计口径，不能相互替代）。

[70份源码一致性](source_identity_audit.json)、[12份Liberty哈希](library_hashes.json)、[局部单元函数核对](drive_cell_function_check.json)、[总验收记录](validation.json)。没有上板验证或SDF门级时序仿真结论。

### 新GDS的Lab5复验

[机器记录](lab5_validation.json)与[导出完整性审计](export_audit.json)均来自43号候选。本轮重新完成导入、seal ring/POC、dummy fill、DRC/LVS/ERC/天线/WB，没有用旧GDS的结果代替。

| 项目 | 本轮实测 | 证据 |
| --- | --- | --- |
| 四角SDC/SPEF/SDF、GDS/DEF/网表完整性 | 通过 | [export_audit.json](export_audit.json) |
| Calibre原始DRC | 2433项，展开21777项 | [完整规则汇总](lab5_drc_post_summary.rpt) |
| 去除课程沿用DRM/ESD/MOM/LUP后的DRC | **0** | [机器记录](lab5_validation.json) |
| Calibre天线 / WB | **0 / 0** | [天线](lab5_antenna_summary.rpt)、[WB](lab5_wb_summary.rpt) |
| 教学LVS | **CORRECT**，605条属性检查，PR电阻容差3.48% | [LVS报告](lab5_lvs_teaching.rpt) |
| 严格LVS | **INCORRECT**，51项IO PR电阻约3.47%参数差异 | [严格报告](lab5_lvs_strict.rpt) |
| ERC | 7项，展开977项，与旧版同类残项 | [ERC汇总](lab5_erc.summary) |

原始DRC非零项未删去或改PDK隐藏。严格LVS与ERC仍需课程/工艺负责人复核；这不是foundry正式签核通过，也未执行postDummy PEX/STA。

服务端运行目录：`eda-runs/20261126-mcmm-hold`（旧布局诊断/失败ECO）、`20261126-ss-core`（新综合）、`20261126-ss-mcmm-pnr`（第一轮新PNR，失败保留）、`20261126-ss-mcmm-margin-pnr`（当前联合收敛）、`20261126-ss-mcmm-lab5`（40号候选，保留失败M2.S.2证据）、`20261126-ss-mcmm-lab5-r2`（43号最终候选的新Lab5）。

## 查看与复现

当前服务器运行目录：

```text
/home/s2400012841/chip-fullstack-2026/eda-runs/20261126-ss-mcmm-margin-pnr
```

在Innovus控制台打开最终检查点：

```tcl
restoreDesign {/home/s2400012841/chip-fullstack-2026/eda-runs/20261126-ss-mcmm-margin-pnr/mynpu/pnr/checkpoints/43_mcmm_final.enc.dat} mynpu_asic_top
```

常规`13_finished`也已更新为相同候选；先前失败的版本在`attempts/`，不应再加载初始r1导出作为最终结果。完整GDS/DEF、四角SDC/SPEF/SDF在运行目录`mynpu/pnr/outputs/final/`。生成流程、预留空间的命令与定点ECO脚本见[MCMM复现说明](../../eda/tsmc180/mcmm/README.md)，新RTL映射后需按新路径重新收敛。
