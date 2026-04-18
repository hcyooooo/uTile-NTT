# X-HEEP + CV-X-IF 面向 Kyber NTT 的 MVP 技术规格（给 Codex 实现）

## 1. 文档目的

本文档给出一个**可直接交给 Codex 落地实现**的最小可行技术方案（MVP），目标平台为 **X-HEEP + CV32E40PX + CV-X-IF**，目标算法为 **Kyber / ML-KEM 的 forward NTT 内层 kernel**。

该版本**不追求一次性实现完整 NTT 加速器**，而是优先实现一组**无状态（stateless）的 packed 自定义指令**，用于替换软件 NTT 内层最频繁的模加、模减和 Montgomery 模乘操作。

---

## 2. 设计目标

### 2.1 目标

- 在 **X-HEEP** 上以最小风险实现 **CV-X-IF 自定义指令**
- 不修改 core decode 和工具链
- 只在软件侧使用 `.insn` + inline asm 调用
- 优先保证：
  - 易实现
  - 易验证
  - 易收敛时序
  - 易与现有 Kyber C 代码集成

### 2.2 非目标

本版本**不包含**以下内容：

- 不实现整块 NTT / INTT memory-mapped accelerator
- 不实现 DMA 驱动的数据流化 NTT
- 不实现带内部 tile 状态的宏指令（如 `ldp/ct2/stp`）
- 不实现 Dilithium / ML-DSA 版本
- 不实现 Keccak 加速
- 不实现自定义 load/store 指令
- 不实现三源操作数 butterfly 指令

---

## 3. 总体设计结论

本次方案采用：

**Stateless Packed NTT Primitives**

即仅实现 3 条寄存器到寄存器、无隐藏状态的 32-bit packed 原语指令：

1. `pq.addq2`
2. `pq.subq2`
3. `pq.mont2`

软件继续保留原始 `poly_ntt()` 的 stage / group / index 控制流，仅把内层 2-coefficient kernel 换成自定义指令。

### 3.1 为什么不用有状态 tile 方案

不采用 `uTile4 + shadow tile RF` 的原因：

1. **CV-X-IF 指令在 issue 阶段是 speculative 的**。如果 accelerator 带内部 tile 状态，需要正确处理 kill / flush / exception / commit 才能保证架构状态一致。
2. **32-bit 写回更适合无状态 packed 指令**。如果做 2-butterfly 宏指令，输出天然是 64-bit，需要额外的读回协议或中间状态缓存。
3. **Codex 更容易实现和调试无状态 ALU 型协处理器**，也更容易做功能等价验证。

因此，MVP 先做**纯原语、纯组合/短状态机、无内部架构状态**版本。

---

## 4. 平台与前提

## 4.1 平台配置

推荐平台：

- SoC: **X-HEEP**
- Core: **CV32E40PX**
- Interface: **CV-X-IF enabled**
- 软件调用方式：**inline asm + `.insn`**

> 注：本 spec 以 `cv32e40px` 为默认目标，不建议继续以 `cv32e40p` 直接实现 XIF 方案。

## 4.2 算法范围

本版本只覆盖：

- 算法：**Kyber / ML-KEM**
- 子模块：**forward NTT 内层 butterfly 所需的 packed arithmetic**
- 模数：`q = 3329`

后续扩展阶段再考虑：

- inverse NTT
- basemul
- ML-DSA / Dilithium 大模数版本

---

## 5. 数据表示

### 5.1 Packed 32-bit 格式

每个 32-bit 寄存器打包 2 个 16-bit coefficient：

- `bits[15:0]`  : lane0
- `bits[31:16]` : lane1

### 5.2 系数取值范围

首版统一要求 accelerator 输出保持在：

- `0 <= coeff < q`

也就是始终输出 canonical range。

这样便于：

- 软件 golden model 对比
- 波形调试
- 单元测试断言

### 5.3 Montgomery 参数

首版固定参数：

- `q = 3329`
- `QINV = 62209`（Kyber 常见 `q^{-1} mod 2^16` 对应实现参数）
- `RLOG = 16`

如果软件版本使用的常量命名不同，以参考实现为准，但硬件对外语义保持 `montgomery_reduce(a * zeta)`。

---

## 6. 指令集规格

## 6.1 指令集合

### 指令 1：`pq.addq2`

#### 功能

对两个 packed 32-bit 输入做 lane-wise 模加。

#### 语义

```text
rd.lane0 = (rs1.lane0 + rs2.lane0) mod q
rd.lane1 = (rs1.lane1 + rs2.lane1) mod q
```

#### 输入

- `rs1`: packed coeff pair
- `rs2`: packed coeff pair

#### 输出

- `rd`: packed coeff pair

#### 结果范围

- 输出两 lane 均满足 `[0, q-1]`

---

### 指令 2：`pq.subq2`

#### 功能

对两个 packed 32-bit 输入做 lane-wise 模减。

#### 语义

```text
rd.lane0 = (rs1.lane0 - rs2.lane0) mod q
rd.lane1 = (rs1.lane1 - rs2.lane1) mod q
```

#### 输入

- `rs1`: packed coeff pair
- `rs2`: packed coeff pair

#### 输出

- `rd`: packed coeff pair

#### 结果范围

- 输出两 lane 均满足 `[0, q-1]`

---

### 指令 3：`pq.mont2`

#### 功能

对 packed 32-bit 输入中的两个 lane 同时做：

```text
montgomery_reduce(coeff * zeta)
```

#### 语义

- `rs1`: packed coeff pair
- `rs2[15:0]`: 16-bit `zeta`
- `rs2[31:16]`: 保留，首版忽略

```text
rd.lane0 = montgomery_reduce(rs1.lane0 * zeta)
rd.lane1 = montgomery_reduce(rs1.lane1 * zeta)
```

#### 输出

- `rd`: packed coeff pair

#### 结果范围

- 输出两 lane 均满足 `[0, q-1]`

---

## 6.2 可选但不建议首版实现的指令

### `pq.caddq2`

功能：对 lane-wise 输入做条件约减。

该指令只有在软件 profiling 明确显示 normalize/canonicalization 开销显著时再加，不纳入 MVP。

---

## 7. 指令编码建议

## 7.1 Opcode

建议使用：

- `custom-0 = 0x0b`

与多篇相关实现保持一致，便于后续对齐和比较。

## 7.2 编码约定

首版建议统一使用 R-type 风格：

```text
.insn r OPCODE, funct3, funct7, rd, rs1, rs2
```

具体建议：

- `pq.addq2` -> `funct7 = 0`
- `pq.subq2` -> `funct7 = 1`
- `pq.mont2` -> `funct7 = 2`

`funct3` 可统一为 `0`。

> 若本地系统已有冲突，可保持语义不变，仅调整 decode 表。

---

## 8. 软件侧 API

建议给软件侧暴露 3 个 inline wrapper：

```c
static inline uint32_t pq_addq2(uint32_t a, uint32_t b) {
    uint32_t r;
    asm volatile (".insn r 0x0b, 0, 0, %0, %1, %2"
                  : "=r"(r) : "r"(a), "r"(b));
    return r;
}

static inline uint32_t pq_subq2(uint32_t a, uint32_t b) {
    uint32_t r;
    asm volatile (".insn r 0x0b, 0, 1, %0, %1, %2"
                  : "=r"(r) : "r"(a), "r"(b));
    return r;
}

static inline uint32_t pq_mont2(uint32_t x, uint16_t zeta) {
    uint32_t r;
    uint32_t z = (uint32_t)zeta;
    asm volatile (".insn r 0x0b, 0, 2, %0, %1, %2"
                  : "=r"(r) : "r"(x), "r"(z));
    return r;
}
```

---

## 9. NTT 软件映射

## 9.1 Cooley-Tukey 内层映射

设：

- `a = pack(r[j], r[j+1])`
- `b = pack(r[j+len], r[j+len+1])`
- `z = zetas[k]`

则 2-lane butterfly 可写成：

```c
uint32_t t = pq_mont2(b, z);
uint32_t u = pq_addq2(a, t);
uint32_t v = pq_subq2(a, t);
```

再写回：

- `u -> r[j], r[j+1]`
- `v -> r[j+len], r[j+len+1]`

## 9.2 目标

只替换 inner kernel，不重写原始 `poly_ntt()` 的高层循环。

### 这样做的优点

- 软件变更最小
- 功能验证最简单
- 容易与参考实现逐步 diff
- 失败定位简单：可以逐轮、逐 stage 对比

---

## 10. 硬件微架构规格

## 10.1 顶层模块划分

建议新增 2 个模块：

- `pqc_xif_coproc.sv`
- `pqc_lane_alu.sv`

推荐结构：

- `pqc_xif_coproc`
  - XIF decode / issue / commit / result 控制
  - 请求锁存
  - 执行调度
- `pqc_lane_alu`
  - `ADDQ2`
  - `SUBQ2`
  - `MONT2`

---

## 10.2 顶层接口职责

### `pqc_xif_coproc`

负责：

- 解析 `issue_req.insn`
- 判断是否命中自定义 opcode/funct
- 锁存：
  - `id`
  - `rd`
  - `rs1`
  - `rs2`
  - `op_kind`
- 处理 `commit_valid`
- 控制 `result_valid/result_ready`
- 生成 `result.data`

### `pqc_lane_alu`

负责：

- unpack 两个 16-bit lane
- 执行 lane-wise 运算
- repack 32-bit 结果

---

## 10.3 关键设计原则

### 原则 1：无隐藏状态

accelerator 内部不得维护跨指令可见的 tile/state RF。

也就是说：

- 每条指令的输出仅由 `rs1/rs2` 决定
- 没有架构可见的内部缓存状态
- 不需要 save/restore accelerator state

### 原则 2：只在 commit 后真正执行/返回结果

XIF 指令在 issue 阶段具有 speculative 属性。

因此要求：

- `issue_valid && issue_ready` 时：只接受/锁存请求
- 不得在 issue 阶段修改任何架构可见状态
- 若该指令后续被 kill / flush，则直接丢弃
- 仅在 `commit_valid` 后执行并允许 result writeback

### 原则 3：先简化面积和时序

首版不做 2-lane 并行乘法器。

推荐：

- `addq2/subq2`：单周期
- `mont2`：两 lane 串行，单乘法器，多周期

---

## 11. `pq.mont2` 推荐实现

## 11.1 数据路径

推荐首版配置：

- 1 个 `16x16 -> 32` multiplier
- 1 个 Montgomery reduction 单元
- 1 组 lane unpack/repack 逻辑

## 11.2 状态机

建议状态机：

- `S_IDLE`
- `S_WAIT_COMMIT`
- `S_EXEC_L0`
- `S_EXEC_L1`
- `S_RESULT`

### 执行流程

1. issue 时锁存 `rs1/rs2/op`
2. 等待 `commit_valid`
3. `lane0` 执行 `montgomery_reduce(coeff0 * zeta)`
4. `lane1` 执行 `montgomery_reduce(coeff1 * zeta)`
5. 打包结果
6. `result_valid` 拉高，等待 `result_ready`
7. 返回 `S_IDLE`

## 11.3 为什么推荐单乘法器

首版优先使用单乘法器，原因：

- 面积更小
- 时序更稳
- Verilator / FPGA 更容易先跑通
- 功能验证更简单

如果后续性能分析表明 `mont2` 成为绝对瓶颈，再扩展为双乘法器版本。

---

## 12. 模运算参考语义

## 12.1 `addq2`

每个 lane：

```text
sum = a + b
if sum >= q: sum -= q
```

## 12.2 `subq2`

每个 lane：

```text
diff = a - b
if diff < 0: diff += q
```

## 12.3 `mont2`

每个 lane：

```text
prod = a * zeta
res  = montgomery_reduce(prod)
if needed:
    canonicalize to [0, q-1]
```

> 具体约减细节以参考 Kyber 软件实现为 golden behavior。

---

## 13. X-HEEP 集成建议

## 13.1 配置层

在 X-HEEP 配置中：

- 切换 CPU 为 `cv32e40px`
- 打开 `set_xif(...)`
- `x_num_rs = 2`
- `x_rfr_width = 32`
- `x_rfw_width = 32`
- `x_mem_width = 32`

## 13.2 顶层连线

将 `pqc_xif_coproc` 连接到 X-HEEP 暴露的 XIF 端口。

推荐放置方式：

- 独立协处理器模块
- 不修改 core 内部 RTL
- 不侵入 decode stage

## 13.3 软件目录建议

建议软件侧新增：

- `sw/include/pq_xif.h`
- `sw/src/pq_xif.c`（可选）
- `sw/applications/kyber_ntt_test/`

---

## 14. Codex 实现任务拆分

## 14.1 任务 1：平台配置

- [ ] 将 X-HEEP CPU 切换为 `cv32e40px`
- [ ] 打开 CV-X-IF 配置
- [ ] 编译最小 bare-metal hello world，确认平台仍可运行

## 14.2 任务 2：RTL 顶层框架

- [ ] 新增 `pqc_xif_coproc.sv`
- [ ] 新增 `pqc_lane_alu.sv`
- [ ] 完成 opcode / funct decode
- [ ] 完成 issue/commit/result 时序骨架

## 14.3 任务 3：实现 `pq.addq2`

- [ ] unpack lane
- [ ] lane-wise 模加
- [ ] repack
- [ ] result writeback
- [ ] 与纯软件模型对比通过

## 14.4 任务 4：实现 `pq.subq2`

- [ ] lane-wise 模减
- [ ] 与纯软件模型对比通过

## 14.5 任务 5：实现 `pq.mont2`

- [ ] 单乘法器版本
- [ ] 两 lane 串行状态机
- [ ] 与纯软件 `montgomery_reduce()` 对齐

## 14.6 任务 6：软件封装

- [ ] 编写 `.insn` inline asm wrapper
- [ ] 写 pack/unpack 辅助函数
- [ ] 写最小单元测试

## 14.7 任务 7：替换 NTT 内层 kernel

- [ ] 保持原有 `poly_ntt()` 框架不变
- [ ] 只替换 2-lane 内层运算
- [ ] 与 reference `poly_ntt()` 输出逐项比对

## 14.8 任务 8：性能评估

- [ ] 对比 baseline 软件版本 cycle
- [ ] 给出 `addq2/subq2/mont2` 单指令功能测试
- [ ] 给出 forward NTT end-to-end cycle 对比

---

## 15. 验证计划

## 15.1 单元测试

### `pq.addq2`

覆盖：

- `0 + 0`
- `q-1 + 0`
- `q-1 + 1`
- 两 lane 分别不同边界

### `pq.subq2`

覆盖：

- `0 - 0`
- `1 - 0`
- `0 - 1`
- 两 lane 分别不同边界

### `pq.mont2`

覆盖：

- `0 * zeta`
- `1 * zeta`
- `max_coeff * zeta`
- 多组真实 `zetas[]`
- 随机测试若干百组

## 15.2 集成测试

- forward NTT 单多项式测试
- 多随机向量测试
- 与 reference C 实现逐项比较 256 个输出 coeff

## 15.3 失败定位建议

建议按以下粒度逐步定位：

1. 单指令测试
2. 单个 butterfly 测试
3. 单个 stage 测试
4. 完整 `poly_ntt()` 测试

---

## 16. 预期收益与 trade-off

## 16.1 优势

该方案的主要优势：

- 实现难度低
- 与 CV-X-IF 协议自然匹配
- 不需要内部状态保存/恢复
- 对 Codex 友好
- 软件改动小
- 调试简单
- 便于后续扩展到更多 packed arithmetic 指令

## 16.2 局限

该方案的局限：

- 峰值性能不如 full NTT accelerator
- 不消除所有 load/store 开销
- 不处理 NTT 的数据重排/流化
- 只覆盖 Kyber-first 场景

这是一种明确偏向 **“先跑通、先验证、先形成可发表原型”** 的方案。

---

## 17. 后续扩展路线

## 17.1 V2

建议第二阶段加入：

- `pq.caddq2`
- inverse NTT
- packed basemul
- `poly_basemul_montgomery` 加速

## 17.2 V3

根据 profiling 再评估：

- 双乘法器 `mont2`
- butterfly 复合指令
- stateful tile 方案
- loose NTT / INTT accelerator
- XIF + XAIF hybrid 设计

## 17.3 ML-DSA 方向

若后续转向 Dilithium / ML-DSA，不建议直接复用当前 16-bit packed 方案，应重新评估：

- 更大模数下的 lane 宽度
- 24-bit / 32-bit coefficient 表示
- `decompose / power2round / hint` 等更合适的 tight-coupled kernel

---

## 18. 最终交付定义

Codex 第一阶段成功标准：

- [ ] `cv32e40px + CV-X-IF` 在 X-HEEP 上成功启动
- [ ] `pq.addq2` / `pq.subq2` / `pq.mont2` 三条指令功能正确
- [ ] inline asm wrapper 可被 C 程序调用
- [ ] forward NTT 内层 kernel 成功替换
- [ ] 完整 forward NTT 输出与 reference 完全一致
- [ ] 提供 cycle 对比结果

---

## 19. 给 Codex 的一句话实现说明

**请在 X-HEEP 的 cv32e40px + CV-X-IF 配置上，实现一个无状态的 packed PQC coprocessor，提供 `pq_addq2` / `pq_subq2` / `pq_mont2` 三条 32-bit 自定义指令，用于加速 Kyber 的 forward NTT 内层 2-coeff butterfly kernel；不实现 tile RF、不实现 whole-NTT accelerator、不改外层 NTT 控制流。**

---

## 20. 参考依据

本 spec 的设计取向主要参考以下思路：

- ATHOS：小输入/小输出、频繁调用的 atomic function 适合 tight-coupled；整块 NTT/INTT 与 Keccak 更适合 loose accelerator
- CHIMERA：带专用状态寄存器的 CR 版本虽然更快，但会增加隐藏状态与实现复杂度；BRU 风格的 ISE 更适合作为低面积、易集成版本
- TYRCA：CV-X-IF 适合将自定义 coprocessor 作为独立模块接入，不必修改 core decode/toolchain
- X-HEEP：推荐使用 `cv32e40px` 与 CV-X-IF 配置进行 coprocessor 集成

