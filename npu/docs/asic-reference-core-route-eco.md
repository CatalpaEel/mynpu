# 原 core、4 µm 电源环的布线后 ECO 记录


原边界的首次详细布线仅报 1 处 METAL5 短路，位于 SRAM bank 0 的地址线和读数据线之间，坐标范围为 (544.460, 836.780) 至 (544.740, 837.060) µm。此时 setup WNS 为 −2.959 ns，220 条路径违例。阶段 06 执行下列命令，在已布线设计上重新调整单元并修复连接。

```tcl
setOptMode -maxDensity $opt_max_density -setupTargetSlack $setup_margin -fixHoldAllowSetupTnsDegrade false
optDesign -postRoute -setup -expandedViews -outDir $out/reports/postRoute_setupFix
```

本次 maxDensity 为 0.97，setup 优化目标为 +1.0 ns。阶段日志中工具报告的密度从 95.134% 升到 95.632%。重布线初始检查报告 44,799 个标记，第 1 至第 6 轮结束分别为 28,195、18,972、16,088、11,522、9,689 和 8,893。第 6 轮中有 5,363 个短路标记和 3,280 个金属间距标记。读这些数时要区分时间点：最初的 1 处短路来自保存的详细布线检查点，后面的数字是路由器修复被 ECO 改动的连线期间产生的内部统计。最终质量应按阶段 06 结束后的 verify_drc 和四角时序报告判断。原始记录在运行目录的 logs/06-ref1.log。
