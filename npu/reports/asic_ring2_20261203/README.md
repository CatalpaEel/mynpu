# 选定后端基线及最终检查

2026-12-10 从 PNR 重新导出后，填充前后全部 8 项适用 LUP 检查均为零，最终原始 DRC 剩余 2416 条。[修正版报告与复现命令](res200/README.md)。

选定运行 20261203-tt-ring2-gap1，修复后检查点 17_low_clean。TT 核心综合，18 ns 优化、20 ns 报告，high effort、门控，原 core，1950 µm PNR die，2 µm 电源环、2 µm 环间距及偏移。Setup uncertainty 0.50 ns，hold uncertainty 0.20 ns。当前 RTL 保留选定运行采用的 RF 行译码实现，bank 响应实验和量化前缀实验已回退。

四角 hold SS/TT/FF0/FF−40 为 +0.216/+0.157/+0.048/+0.037 ns。四角 setup 为 −2.347/+4.838/+6.222/+6.403 ns。SS setup 按用户要求只报告。原生 DRC、核心 PG 和天线通过。常规连通性仍有 VDDPST/VSSPST 分类记录。

本目录包含实际路径报告及 Calibre 原始摘要。最终 seal ring 外框为 (-15,-15)–(1965,1965) µm。最终 GDS 排除 ref、TEXT、prBoundary、SEALRING 四个标记层后，实际出现的 36 层净空下界为 4.82 µm。

Calibre 天线和 WB 均为零，教学 LVS CORRECT，严格 LVS INCORRECT（IO 电阻参数约 3.47% 差异），最终 DRC 2433 个压缩记录，主要为 ESD/LUP。严格 ERC 也有残项。命令完成不代表投片签核通过。

复现修复顺序为 mcmm/recipes/fix_selected_drc.tcl、fix_selected_antenna.tcl、fix_selected_low.tcl，均从实际检查点恢复。导出应将 pnr_07_export.tcl 的恢复点改为 17_low_clean。运行依赖本机工艺库和冻结后端目录。仓库不包含工艺库与完整 GDS/OA 数据。

[完整记录](../../docs/asic-ring2-final-signoff-20261203.md)
