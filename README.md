# k-pqc-frodo

K2015 · 保守格密钥封装 · **v0.1.1** · K `>=0.8.5` · [MIT](LICENSE) · [生态目录](https://github.com/kense-labs/kense/tree/main/ecosystem)

FrodoKEM 保守 LWE 矩阵密钥封装：Z_q (q=32768/65536) 矩阵乘加、Frodo Encode/Decode 舍入协调及 FO 重加密隐式拒绝。

## 架构与安装

根门面 [`pqc_frodo.k`](pqc_frodo.k) 暴露公开类型与 API，核心实现隔离在 [`internal/`](internal/) 目录。

在消费项目运行以下命令安装并锁定兼容版本，随后在源码中 `import pqc_frodo;`：

```sh
k add kense-labs/k-pqc-frodo --version "^0.1.1"
k lock
k audit
```

## 本地验证与版本演进

[实现](pqc_frodo.k) · [端到端测试](tests/e2e.k) · [形式化验证与反例](verification/README.md) · [变更日志](CHANGELOG.md)

```sh
k task ci
# 或分步执行：
k install --locked --offline
k test --locked --offline
k verify
k build --locked --offline
k publish --dry-run
```

验证域：参数集 (512=非法/640/976/1344/2048=非法) x 噪声幅度 (1..2) x 密文篡改 (0=正常/1=篡改B'/2=篡改C) 共 30 组状态。

[设计](DESIGN.md)、[接口草案](API.md)与[验收规划](ACCEPTANCE.md)保留立项约定；版本演进遵循 [SemVer 2.0.0](https://github.com/kense-labs/kense/blob/main/ecosystem/VERSIONING.md)。
