# 2026-12-10 最终版图的 RES200 修正

## 从 PNR 导出重跑的生产流程

运行目录为 `eda-runs/20261210-ring2-lup-closure`。从 17_low_clean 的 PNR 导出重新导入 Virtuoso，1950 µm 签核模板通过信号 PAD、前驱动器及输入电阻的实例变换，把 RPDUMMY 边界转换到芯片坐标，在本地芯片顶层生成九个 RES200。OA 名称为 `LUPWDMY/dummy4`，stream map 将其映射为 GDS 255/9，Calibre 将该层解释为电阻识别。填充前、填充后及最终 OA 库再次导出的九个多边形已逐个对比。

最终交付文件为该目录的 `outputs/mynpu_asic_top_postDummy.gds`，SHA-256 为 `bd899c5755cf21dc2e48eab37b9c589ca443550ae38fbddf27b76835669c1c7f`。1.8 V core / 3.3 V IO 配置下，填充前后 LUP.1g、LUP.2g、LUP.3.1g、LUP.3.3g、LUP.4g、LUP.5.1g、LUP.5.3g 和 LUP.6 均实际执行，层次及展开计数均为零。运行器在两个阶段均检查报告，规则缺失或计数非零会停止。最终 DRC 仍有 2416 条，涉及 ESD、DRM 和 MOM。教学 LVS 通过，严格 LVS 的 PR 阻值差异和 ERC 残项保留。[逐项验收与文件哈希](closure.json)

## 旧冻结 GDS 的修复与对照实验

九个 PDDW0204CDG 的输入保护电阻在库 SPICE 中是 R_91（NET_13 到 PAD，248.8 Ω），在提取网表中是 B776_PREDRV/R89（3 到 5，257.44 Ω）。提取的 3 端接 PAD，5 端接保护节点。标记附近的 M3/M4、M81/M82 分别把保护节点接到 NMOS 和 PMOS 的源漏。原始 GDS 未用 RES200 标出这些电阻，默认 LUP 网络识别穿过电阻，将其后的器件纳入直接连接 PAD 的检查。

修正只在最终顶层叠加九个 255/9 RES200 多边形，覆盖已核实的 R89 的 RPDUMMY 区域。Rev 2.14a 的默认规则在该标记与多晶硅电阻体相交处断开 LUP 识别用的连接。12 µm 限值、器件图形和检查开关保持原值。冻结输入用以下命令从仓库根目录生成修正版，输出路径应为新文件。

```sh
python3 npu/eda/tsmc180/lab5/annotate_ring2_res200.py ORIGINAL_POSTDUMMY.gds OUTPUT_RES200.gds
```

- 输入 SHA-256 为 `12e7ad6479ffdf704fe50c3aa45ebb514b575c66e9d7f931612ba82ef3036244`。
- 输出 SHA-256 为 `f8dd519e2209fd3c9c83adf7fb23f15584fee24c1686c9797633c021116da68a`。
- 服务器归档在 `eda-runs/20261210-lup3-devices/`。版图为 `mynpu_asic_top_postDummy_res200.gds`。
- 整芯片完整 523 项 DRC：LUP.3 从 1（9）变为 0（0），LUP.5 从 16（40）变为 0（0）。IO 环控制实验中只标一个 PAD，LUP.3 展开数从 9 降到 8。详见[原始整芯片报告](drc_post.rpt)。
- 天线和 WB 均为零。与上版严格 LVS 提取的 layout.sp 逐字节相同。教学 LVS 通过，严格 LVS 的 PR 阻值差异仍在，ERC 仍为 7（977）。原始 DRC 共 2416（21728），剩余 ESD、MOM 和 DRM。
