# 指令
## 根据configs下的py文件配置mcu
make mcu-gen PYTHON_X_HEEP_CFG=../../../configs/cv32e40px_xif_bitrev.py
## 仿真
make sim
cd build/xheep_cvxif_bitrev_1.0.0/sim-modelsim/
make run PLUSARGS="c firmware=../../../sw/build/main.hex"