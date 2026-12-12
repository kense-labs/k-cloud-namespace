# k-cloud-namespace

K0997 · 命名空间信息 · **实验性实现** · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

通过调用方已连接的可信代理读取 Kubernetes v1 完整命名空间快照，最多 1 MiB 和 1024 项。按新鲜快照创建缺失项，已有活动项重放不发送请求，删除中拒绝。连接由库关闭，错误保留输出，写入超时须重新列举。只支持 Content-Length，不含 TLS、鉴权、分页、并发冲突重试和真实集群验证。

## 使用与验证

在消费项目运行 `k add kense-labs/k-cloud-namespace` 和 `k lock`，然后在源码中使用 `import cloud_namespace;`。

[实现](cloud_namespace.k) · [端到端示例](tests/e2e.k) · [验证记录与反例](verification/README.md)

~~~sh
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
~~~

五个名称、三种 UID、三种阶段与完整、续页、坏尾项组合。检查 UID 与名称冲突、版本、失败隔离。TCP 回环另测创建、重放、403、删除与超时。未穷举 HTTP 分片和任意 JSON。

[设计](DESIGN.md)、[接口草案](API.md)和[验收规划](ACCEPTANCE.md)保留立项时的约定。已验证边界以当前证据为准。
