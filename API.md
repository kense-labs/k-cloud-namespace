# 命名空间信息接口草案

建议导入名为 `cloud_namespace`。以下为讨论用伪签名，未承诺 K ABI。

```text
list_namespaces(input, options) -> Result
namespace_diagnostic(error) -> Diagnostic
```

| 契约 | 含义 |
| --- | --- |
| 输入 | 资源声明及服务快照，首个夹具使用「为命名空间信息构造最小有效资源声明及服务快照，调用 list_namespaces。对照组覆盖首次创建和相同声明再次执行」 |
| 成功 | 返回变更集与状态，可按[验收用例](ACCEPTANCE.md)复核 |
| 失败 | 保留错误分类和出错上下文。服务拒绝时不伪造成功状态 |
| 生命周期 | 调用方持有输入。跨调用保存的数据须显式复制或转移所有权 |

## SELinux MCS 标签与 RootlessKit 子 UID/GID 映射（opencontainers/selinux、rootlesskit/v3）

- `selinux_parse`、`selinux_format`：编解码 `user:role:type:s0[:cX,cY]` 安全上下文，校验严格排序的互异 MCS 类别对（`0 <= c1 < c2 <= 1023`）。
- `mcs_reserve`、`mcs_release`：有界 64 槽 MCS 类别对分配与释放，拦截冲突重复分配。
- `subid_parse(text, target_user, min_count, out)`：解析 `/etc/subuid` 或 `/etc/subgid` 区间，校验起始值非零、总数不小于下限（如 65536）、不溢出 `u32` 且与同文件其他条目无重叠。
