# k-cloud-namespace

K0997 · 命名空间信息 · **实验性实现** · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

读取与创建 Kubernetes Namespace 快照，并新增面向 opencontainers/selinux 的安全上下文编解码与有界 MCS 类别对互斥分配器，以及面向 rootlesskit/v3 的 /etc/subuid 与 /etc/subgid 非重叠区间校验解析。

## 使用与验证

在消费项目运行 `k add kense-labs/k-cloud-namespace` 和 `k lock`，然后在源码中使用 `import cloud_namespace;`。

[实现](cloud_namespace.k) · [端到端示例](tests/e2e.k) · [验证记录与反例](verification/README.md)

~~~sh
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
~~~

保留原 135 项 Namespace 快照判据，新增 32 项 SELinux 上下文与 MCS 冲突判据及 32 项 RootlessKit subuid 区间重叠与最小容量判据，共 199 项。

[设计](DESIGN.md)、[接口草案](API.md)和[验收规划](ACCEPTANCE.md)保留立项时的约定。已验证边界以当前证据为准。
