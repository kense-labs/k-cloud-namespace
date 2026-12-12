# 有限域契约验证

- 实现提交 `ea4e2b3a8fbb5e1bd499026be244a357f04f48bb`，工具 `k v0.4.1-65-gaa152f5 (runtime ad0b647c1a57)`
- [端到端程序](../tests/e2e.k) 通过。验证范围为通过调用方已连接的可信代理读取 Kubernetes v1 完整命名空间快照，最多 1 MiB 和 1024 项。按新鲜快照创建缺失项，已有活动项重放不发送请求，删除中拒绝。连接由库关闭，错误保留输出，写入超时须重新列举。只支持 Content-Length，不含 TLS、鉴权、分页、并发冲突重试和真实集群验证。
- [独立判据及枚举](model.k) 生成 135 个观察值，期望为真的有 4 个，为假的有 131 个。
- 输入边界为五个名称、三种 UID、三种阶段与完整、续页、坏尾项组合。检查 UID 与名称冲突、版本、失败隔离。TCP 回环另测创建、重放、403、删除与超时。未穷举 HTTP 分片和任意 JSON。
- 契约文件 SHA-256 为 `ecffd6f4a2fcd63a22c81ac024c4ded723378bb0260f8faf13a970bcfb3363f9`。

## 结果

```text
states: 269 generated, 135 distinct, 0 left on queue, depth 2
actions (times enabled): Done=134 Evaluate=134
VERDICT: PASS
states: 271 generated, 136 distinct, 0 left on queue, depth 2
actions (times enabled): Done=135 Evaluate=135
VERDICT: PASS
```

TLC 穷举前 N−1 和全部 N 个观察值。每个编号由 K 测试程序的循环确定。每行包含编号、独立预期、实际判定与后置条件。模型校验判定相符且后置条件成立。检查对象是实际 K 代码在有限域内的结果表，不覆盖未枚举输入、真实并发交错、编译器正确性或外部服务行为。

## 反例

在临时副本把 `old.name[..] == item.name[..] || old.uid[..] == item.uid[..]` 改为 `old.name[..] == item.name[..]` 后，第 0 号观察值出现反例。预期 0，实际 1，后置条件 1。模型中反转 Observed 判断也触发 ContractHolds 违规。原始源码未被更改。

## 复核

运行 `k run tests/e2e.k` 和 `k run verification/model.k`。正式复核使用 kense 主仓库的 [验证脚本](https://github.com/kense-labs/kense/blob/main/ecosystem/verify.py) 和 dmoka/skills 的 model-check-design 工具。
