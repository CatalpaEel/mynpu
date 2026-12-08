# 当前选定 RTL 的 EGo1 实现证据

冻结运行 eda-runs/20261203-ego1-selected-rtl，器件 xc7a35tcsg324-1，10 MHz。source_manifest.json 记录编译输入哈希，artifacts.json 记录本服务器 bit/MCS 路径和哈希。未进行本版本的板测。

复现命令在仓库根执行，输出目录须为新目录。

```bash
python3.12 npu/fpga/ego1/build.py   --out /your/new/build-directory   --vivado /path/to/vivado   --clock-mhz 10 --area-medium --cpu-rf-lutram --cnn-dsp
```

实现阶段的容量、时序和 bitstream 检查已通过，CDC 与方法学残项详见 [版本检查记录](../../docs/selected-version-review-20261204.md)。implementation_pass.txt 表示实现脚本的检查完成，CDC Critical 仍需独立审查。
