# 有限域契约验证

- 实现提交 `285ae1e85ef66aaa2929d89dee9544bb5c2243af`，工具 `k v0.4.1-65-gaa152f5 (runtime ad0b647c1a57)`
- [端到端程序](../tests/e2e.k) 通过。验证范围为读取与创建 Kubernetes Namespace 快照，并新增面向 opencontainers/selinux 的安全上下文编解码与有界 MCS 类别对互斥分配器，以及面向 rootlesskit/v3 的 /etc/subuid 与 /etc/subgid 非重叠区间校验解析。
- [独立判据及枚举](model.k) 生成 199 个观察值，期望为真的有 12 个，为假的有 187 个。
- 输入边界为保留原 135 项 Namespace 快照判据，新增 32 项 SELinux 上下文与 MCS 冲突判据及 32 项 RootlessKit subuid 区间重叠与最小容量判据，共 199 项。
- 契约文件 SHA-256 为 `c0330b5762af60ced59dbf194197fbe578b8eacf37ef4a0e4299d94ddec5459d`。

## 结果

```text
states: 397 generated, 199 distinct, 0 left on queue, depth 2
actions (times enabled): Done=198 Evaluate=198
VERDICT: PASS
states: 399 generated, 200 distinct, 0 left on queue, depth 2
actions (times enabled): Done=199 Evaluate=199
VERDICT: PASS
```

TLC 穷举前 N−1 和全部 N 个观察值。每个编号由 K 测试程序的循环确定。每行包含编号、独立预期、实际判定与后置条件。模型校验判定相符且后置条件成立。检查对象是实际 K 代码在有限域内的结果表，不覆盖未枚举输入、真实并发交错、编译器正确性或外部服务行为。

## 反例

在临时副本把 `        if pool.used_c1[i] == lo && pool.used_c2[i] == hi { return false; }` 改为 `        if false && pool.used_c1[i] == lo && pool.used_c2[i] == hi { return false; }` 后，第 159 号观察值出现反例。预期 0，实际 1，后置条件 1。模型中反转 Observed 判断也触发 ContractHolds 违规。原始源码未被更改。

## 复核

运行 `k run tests/e2e.k` 和 `k run verification/model.k`。正式复核使用 kense 主仓库的 [验证脚本](https://github.com/kense-labs/kense/blob/main/ecosystem/verify.py) 和 dmoka/skills 的 model-check-design 工具。
