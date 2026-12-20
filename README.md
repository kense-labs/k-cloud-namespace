# k-cloud-namespace

K0997 · 命名空间信息 · **v0.2.0** · K `>=0.8.5` · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

读取与创建 Kubernetes Namespace 快照，并新增面向 opencontainers/selinux 的安全上下文编解码与有界 MCS 类别对互斥分配器，以及面向 rootlesskit/v3 的 /etc/subuid 与 /etc/subgid 非重叠区间校验解析。

## 架构与安装

根门面 [`cloud_namespace.k`](cloud_namespace.k) 暴露公开类型与 API，核心实现隔离在 [`internal/`](internal/) 目录。

在消费项目运行以下命令安装并锁定兼容版本，随后在源码中 `import cloud_namespace;`：

```sh
k add kense-labs/k-cloud-namespace --version "^0.2.0"
k lock
k audit
```

## 本地验证与版本演进

[实现](cloud_namespace.k) · [端到端测试](tests/e2e.k) · [形式化验证与反例](verification/README.md) · [变更日志](CHANGELOG.md)

```sh
k task ci
# 或分步执行：
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
k publish --dry-run
```

验证域：保留原 135 项 Namespace 快照判据，新增 32 项 SELinux 上下文与 MCS 冲突判据及 32 项 RootlessKit subuid 区间重叠与最小容量判据，共 199 项。

[设计](DESIGN.md)、[接口草案](API.md)与[验收规划](ACCEPTANCE.md)保留立项约定；版本演进遵循 [SemVer 2.0.0](https://github.com/kense-labs/kense/blob/main/ecosystem/VERSIONING.md)。
