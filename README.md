# mynpu

2026-12-10 从 PNR 重新导出后，填充前后全部 8 项适用 LUP 检查均为零，最终原始 DRC 剩余 2416 条。[修正版报告与复现命令](npu/reports/asic_ring2_20261203/res200/README.md)。

当前选定 ASIC/FPGA 版本及问题清单见[版本检查记录](npu/docs/selected-version-review-20261204.md)。

当前固定实板版本：[ego1-10mhz-20261116](npu/fpga/ego1/versions/ego1-10mhz-20261116/README.md)，
硬件源码为 `53655b5`，PC物理地址访问修正为 `824c109`。
Vivado 2023.2 的10MHz镜像已在EGo1实板通过2021次推理，JTAG 100kHz，运行阶段不暂停CPU。
bit/MCS、源码、程序/模型及原始记录均已归档；固定标签为 `ego1-board-running-10mhz-20261116`。
实板priv错误的定位与PC配置修正见[运行态板测记录](npu/fpga/ego1/SBA-RUNNING-20261116.md)。
后续main源码变更需要另行验证，不能自动沿用该固定版本的结论。

> 当前选定 ASIC 后端为 TT 综合、原 core、2 µm 电源环版本。四角 hold 通过，最差 +0.037 ns；SS setup 为 −2.347 ns。原生 DRC/PG/天线通过，Calibre 天线/WB 为零，严格 LVS 与 ESD DRC 仍有残项，最终 GDS 排除 ref、TEXT、prBoundary、SEALRING 四个标记层后，实际出现的 36 层净空下界为 4.82 µm。见[最新后端证据](npu/reports/asic_ring2_20261203/README.md)。外部访问采用 JTAG SBA，主线无 GPIO。

基于 CV32E40P 的整数 NPU，使用独立 Matrix、CNN、Vector 计算单元和软件任务调度。
本文描述当前默认设计；配置来源为 [build_config.json](npu/build_config.json)，接口以 RTL 和软件头文件为准。

历史 **`fpga/ego1-board-20261114-afb74fd` 的板级工具与冻结归档**已保留，集成情况见[合并验证](npu/fpga/ego1/MERGE-20261114.md)。
其中旧板测SoC基线为`afb74fd`、硬件源码对应`03e2870`；当前JTAG-only开发设计与它不同。
旧归档在10MHz系统、100kHz外接JTAG下，使用CPU暂停/恢复流程通过2021次推理。
其源码、镜像、PC程序、原始记录及限制见[旧固定上板版本说明](npu/fpga/ego1/versions/ego1-10mhz-20261114/README.md)。

## 设计架构

```mermaid
flowchart LR
 J[JTAG / Debug Module / SBA] --> X[XBAR]
 C[CV32E40P CPU] --> CFG[MMIO / 任务队列 / 依赖事件]
 C --> X
 CFG --> M[Matrix：4×4 外积]
 CFG --> N[CNN：3×3 DOT9]
 CFG --> V[Vector：INT32 / 4×INT8 SIMD]
 M <--> X
 N <--> X
 V <--> X
 M --> Q[可选共享量化 QT01]
 N --> Q
 Q --> X
 X <--> S[2×8 KiB SRAM]
 X <--> R[256 B RF：8 bank，各1R1W]
 X <--> F[4条流FIFO，各8×32bit]
```

- Matrix：INT8/INT16 输入、INT32 累加；CNN：U8×I8 DOT9、INT32 累加。
- Vector：通用整数指令与最多16条指令的程序模式，4个32bit临时寄存器。
- Matrix/Vector/CNN 各有4项任务队列，支持软件标记依赖事件、完成计数及独立 IRQ。
- Stream 负责地址、窗口与数据搬运；计算核处理操作数。软件负责任务分块、配置修改时机和资源同步。
- RF 由软件显式管理。gather 读口需按物理 bank 仲裁；1R1W 同址同时读写返回旧值。
- 模型程序和数据通过 JTAG SBA 装载；计算单元通过 XBAR、RF 和流 FIFO 交换数据。

## 软件与验证

软件支持 GEMM、批量 GEMM、逐元素运算、步长/广播、转置、归约及3×3卷积组合。
高级 API 的布局覆盖范围和调度代价见[软件任务层](npu/docs/general-workloads.md)，硬件布局与事件见[LY01 / EV01](npu/docs/layout-events.md)。

JTAG-only回归的MNIST为**21,005周期/张（从CPU启动MMIO提交计时）**；包含串行启动命令阶段为21,728周期，其中723周期发生在提交前。历史21,008周期使用旧Host测试口的启动计时口径，不能把两者差异视为计算优化。输入下载单独统计，不计入上述推理时间。
这是一项回归负载，不能代表所有算子组合的吞吐。[RF功能与性能证据](npu/docs/rf1r1w.md)。

从仓库根目录运行，VCS 回归需要相应工具和许可证；每次使用新的 `--tag`：

```sh
python3.12 npu/scripts/gen_sources.py
python3.12 npu/tests/test_task_graph.py
python3.12 npu/scripts/run_vcs.py --suite latency --tag my_latency
python3.12 npu/scripts/run_vcs.py --suite jtag --tag my_jtag
python3.12 npu/scripts/run_vcs.py --suite workloadcpu --tag my_workloads
```

## ASIC 完整后端结果（2026-11-18）

当前源码（53655b5加Genus端口语法兼容修复）已完成 **1950µm、9信号PAD、最终r1** 后端：

| 指标 | 结果与口径 |
| --- | --- |
| 工艺 / 系统频率 | TSMC 180nm / 50 MHz |
| Die / Seal Ring外框 | 1950×1950 / 1980×1980 µm |
| 综合cell面积 | 2.569738 mm²，含两块SRAM，不含PAD/CTS/布线 |
| PNR核心非filler面积 | 2.634323 mm²，含SRAM，不含外围IO与core filler |
| 布线后setup / hold WNS | +0.457 / +0.020 ns |
| 布线后JTAG/MNIST功能回归 | 34项通过，零延迟、未回标SDF |

[本轮完整报告](npu/docs/asic-main53655b5-signoff-20261118.md)保留了检查口径：课程规则排除后DRC为0；LVS在教学PR容差下CORRECT，严格PR参数偏差及ERC残项仍待评审。
没有完成Dummy后PEX/STA、多角或IR/EM签核，不能据此宣称正式投片签核全部通过。

后端复现从[完整GUI教程](npu/docs/backend-gui-lab.md)和[工作区生成工具](npu/eda/tsmc180/gui_lab/README.md)开始；脚本、结果和旧版参考的分工见[后端文件入口](npu/eda/tsmc180/README.md)。

## 项目导航

| 入口 | 内容 |
| --- | --- |
| [npu/](npu/README.md) | 目录、配置与开发入口 |
| [RTL导航](npu/rtl/README.md) | 当前模块与源文件清单 |
| [软件与MNIST](npu/mnist/README.md) | 固件、整数镜像与回归 |
| [文档索引](npu/docs/README.md) | 现行接口说明与实现专题 |
| [EDA流程](npu/eda/tsmc180/README.md) | ASIC构建脚本及独立运行目录 |
| [EGo1工程](npu/fpga/ego1/README.md) | 板级准备；尚无本版Vivado实现结果 |
| [格式约定](FORMATTING.md) | 代码格式与检查入口 |

[报告索引与逐文件审计](npu/reports/README.md)仅保留当前版本证据。
已撤回方案与被替代的阶段文档从工作树删除，历史可通过Git查看。EDA日志、网表和检查点等生成物不入库。
