# 任务一准备

## 环境

先进入 `core-v-mini-mcu` 环境：

```bash
conda activate core-v-mini-mcu
```

这台机器里 `~/.local/bin/python` 会抢在 conda 环境前面，所以如果你看到 `python --version` 还是 2.7，再执行一次：

```bash
export PATH="$(dirname "$(which python3)"):$PATH"
```

确认后应满足：

```bash
python --version
python -c "import hjson, mako, jsonref; print('deps ok')"
```

## MCU 配置

任务一对应的配置文件是 [configs/cv32e40px_xif_bitrev.py](/home/icer/Desktop/x-heep_cropo_template/configs/cv32e40px_xif_bitrev.py:1)：

- CPU 已切到 `cv32e40px`
- `CvXIf(...)` 已打开
- `x_num_rs=2`、`x_id_width=4` 等参数已配置

顶层 `Makefile` 已处理 Python 3 入口，你直接运行：

```bash
make mcu-gen PYTHON_X_HEEP_CFG=../../../configs/cv32e40px_xif_bitrev.py
```

生成后的 X-HEEP 配置里也已经落到了 `cv32e40px + XIF`，例如：

- [core_v_mini_mcu_pkg.sv](/home/icer/Desktop/x-heep_cropo_template/hw/vendor/esl_epfl_x_heep/hw/core-v-mini-mcu/include/core_v_mini_mcu_pkg.sv:30)
- [cpu_subsystem.sv](/home/icer/Desktop/x-heep_cropo_template/hw/vendor/esl_epfl_x_heep/hw/core-v-mini-mcu/cpu_subsystem.sv:64)
- [testharness.sv](/home/icer/Desktop/x-heep_cropo_template/hw/vendor/esl_epfl_x_heep/tb/testharness.sv:188)

## 后续

你自己编译时可以继续跑：

```bash
make app PROJECT=hello_world
```

如果要仿真：

```bash
make sim
cd build/xheep_cvxif_pqc_1.0.0/sim-modelsim/
make run PLUSARGS="c firmware=../../../sw/build/main.hex"
```
