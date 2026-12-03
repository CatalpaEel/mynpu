# 2 µm 电源环版本最终检查记录

本轮选用 20261203-tt-ring2-gap1 的 17_low_clean 检查点，重新导出 GDS、网表、DEF、SDC、SPEF 和 SDF。独立签核目录为 eda-runs/20261203-ring2-final-signoff。已执行网表转换、Virtuoso 导入、seal ring、POC、dummy fill、最终 Calibre DRC、严格/教学 LVS、ERC、天线和 Wire Bond 检查。

Seal ring 实例外框实测 (-15,-15)–(1965,1965) µm，即 1980 µm 见方。文字标签可超出这个范围。直边原生单元的内缘测量为边界外 4.82 µm，最终全层、角部和 dummy 图形相对 seal ring 的最小净空尚未完成独立全局测量，至少 1 µm 的要求仍待验收。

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
