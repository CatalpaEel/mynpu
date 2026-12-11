# 2 µm 电源环版本最终检查记录

2026-12-10 从 PNR 重新导出后，填充前后全部 8 项适用 LUP 检查均为零，最终原始 DRC 剩余 2416 条。[修正版报告与复现命令](../reports/asic_ring2_20261203/res200/README.md)。

本轮选用 20261203-tt-ring2-gap1 的 17_low_clean 检查点，重新导出 GDS、网表、DEF、SDC、SPEF 和 SDF。独立签核目录为 eda-runs/20261203-ring2-final-signoff。已执行网表转换、Virtuoso 导入、seal ring、POC、dummy fill、最终 Calibre DRC、严格/教学 LVS、ERC、天线和 Wire Bond 检查。

Seal ring 实例外框实测 (-15,-15)–(1965,1965) µm，即 1980 µm 见方。文字标签可超出这个范围。直边原生单元的内缘测量为边界外 4.82 µm，2026-12-04 已追加独立几何审计，覆盖列出的 26 个工艺图层、dummy、角部及带线宽/端部延伸的 PATH，共 23,884,155 个内部图形。内部包围盒为 (0,0)–(1950,1950) µm，seal ring 所有受查图形到此包围盒的保守距离下界为 4.82 µm，满足至少 1 µm。文字与识别标记层不作为制造净空对象。

| 检查 | 结果 |
|---|---|
| 原生 DRC / 核心 PG / 天线 | 通过 |
| 四角 hold SS/TT/FF0/FF−40 | +0.216 / +0.157 / +0.048 / +0.037 ns |
| 四角 setup SS/TT/FF0/FF−40 | −2.347 / +4.838 / +6.222 / +6.403 ns |
| Calibre 天线 | 0 |
| Wire Bond | 0 |
| 教学 LVS | CORRECT |
| 严格 LVS | INCORRECT |
| 最终 DRC | 2433 个压缩结果记录，展开为 21777 |

最终 DRC 非零规则为 ESD.24g 30（展开 270）、ESD.25g 2384（展开 21456）、LUP.3.3g_3.3V 1（展开 9）、LUP.5.3g_3.3V 16（展开 40）、MOM.R.2 1、DRM.R.1 1。规则名称和计数取自本轮 summary.rpt，原因尚待逐标记诊断。严格 LVS 和 ERC 残项未消除，不能称为投片签核通过。SS setup 按用户要求只报告。

最终版图为 eda-runs/20261203-ring2-final-signoff/outputs/mynpu_asic_top_postDummy.gds。原始检查分布在 drc_post、lvs_strict、lvs、antenna、wb 目录。运行结束标记只说明命令完成，判定以各原始报告为准。

## 2026-12-04 残项处置

最终 GDS 的 SHA-256 为 12e7ad6479ffdf704fe50c3aa45ebb514b575c66e9d7f931612ba82ef3036244，净空复核采用文末的全层脚本。

严格 LVS 仍保留原始失败证据，课程规定的 PR 3.48% 容差版本已为 CORRECT。电源识别变量已包含 VDD/VSS/VDDPST/VSSPST，未发现可通过补充四个名称解决的 ERC 缺项。ERC 规则名与库发布说明已知项相符，仍需按实例对应验证。ESD 原始库单独检查复现相同 30/2384 计数，属于已记录例外。LUP 的实际跨实例条件尚未关闭。

EM/IR 静态求解先前报缺少 PGV，早期求解也无法生成技术库。当前提供的 typical captable 不足以完成该次电网求解，未取得可信 IR/EM 数值。需要匹配的 PGV/提取与 EM 模型。SS setup 沿用用户只报告的要求，未改 SDC 或路径以掩盖负裕量。

## 2026-12-08 最终 GDS 净空复核

原脚本白名单为 26 个层号。补查脚本 sealring_all_layers.py 按最终顶层实际引用的 BOUNDARY 和 PATH 枚举，覆盖 40 个有图形的层号。只排除 PDK 映射的 0 (ref)、59 (TEXT)、62 (prBoundary)、126 (SEALRING) 后，余下 36 层的内部包围盒仍为 (0,0)–(1950,1950) µm，计算出的净空保守下界为 4.82 µm。含标记层时包围盒下界为 0 µm，此结果不能用于判定实际图形短接。脚本与原始输出在 npu/reports/asic_ring2_20261203/sealring_all_layers.*。
