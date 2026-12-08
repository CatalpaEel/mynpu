# 选定 ASIC/FPGA 版本检查

检查基点为 main 29bb418。FPGA 构建冻结输入的 72 份编译源码与当前源码逐一哈希匹配。CPU RF 使用 FPGA 专用 LUTRAM 实现，CNN 采用 DSP 映射。容量和队列配置来自 build_config.json。

## FPGA 布局布线结果

Vivado 2025.2，EGo1 V2.2，xc7a35tcsg324-1，10 MHz，area-medium。已完成综合、布局布线及 bit/MCS 生成。LUT 20214/20800（97.18%），FF 13173/41600，DSP 55/90，RAMB36 4/50。Setup +40.318 ns，hold +0.013 ns。34402 条需布线网络全部完成，路由错误 0。原始报告及镜像哈希见 [FPGA 证据](../reports/fpga_selected_20261203/)。

## 检查发现与限制

| 项目 | 事实与影响 |
|---|---|
| LUT 余量 | 仅剩 586 个。实现通过，后续配置或功能变化应重新实现。 |
| Hold 余量 | 13 ps，当前约束下通过。 |
| 复位跨域 | report_cdc 有 19 处 CDC-7 Critical。板顶层 sys_rst_ni 在 clk_sys 域同步释放，再传给 JTAG DTM/TAP 的异步复位。需要独立审查 TCK 域的释放方式和停钟时行为。 |
| 其他 CDC | 2 处 CDC-2、263 处 CDC-15。部分来自 DMI 握手多位数据通道，须逐通道核对稳定窗口与握手，不能仅按数量认定错误或豁免。 |
| 时序覆盖 | 无无时钟寄存器、无未约束内部端点、无组合环。复位输入和 LED 输出有显式 false path，故无对应 IO delay。 |
| DRC/方法学告警 | DSP 流水线、BRAM 异步控制、LUT 驱动异步复位等仍有 Warning。bitstream 检查通过不等于 CDC 审查关闭。 |
| 实板 | 本次 bitstream 尚未实板测试。历史板测结果属于另一份冻结版本。 |

## ASIC 对应基线

选定 20261203-tt-ring2-gap1，最新物理检查点为 17_low_clean。原 core、1950 µm 内部布局、2 µm 电源环，setup uncertainty 0.50 ns、hold uncertainty 0.20 ns。四角 hold 最差 +0.037 ns，SS setup −2.347 ns。详细残项见[最终记录](asic-ring2-final-signoff-20261203.md)。

课程 Lab 5 第 7.3 节单独评估 DRM/ESD/MOM/LUP，保留原始非零报告。当前 Calibre 残项都属于这些类别。已对比 /lec/pdk，IO GDS/SPI 哈希与本地相同。原始 PDDW0204CDG 单独检查复现 30 条 ESD.24g 和 2384 条 ESD.25g。原始报告零标记目标仍未达到。课程第 10.2 节描述同类 3.47% PR 电阻差异及 3.48% 教学容差。课程参考 https://full-stack-ai-chip.tianyuj.com/lab-5/ 。

Seal ring 外框固定 1980 µm，最终 GDS 排除 ref、TEXT、prBoundary、SEALRING 四个标记层后，实际出现的 36 层净空下界为 4.82 µm。2 µm 电源环尚无成功的 EM/IR 求解结果，供电裕量未知。

本次仅整理证据和检查问题，RTL 保持选定版本。

## 本轮运行态 JTAG 回归

VCS JTAG RUNNING PASS，1161 项检查，2278 次授权、2278 次响应，1996 次竞争重叠，CPU 取指 2034575 次、数据访问 905011 次、Vector 活动 870991 次，最大等待 1。该数字来自 CPU 运行期间 SBA 并发仿真，不代替 CDC 结构审查和实板验证。原始结果见 FPGA 证据目录的 jtag_running_regression.json。
