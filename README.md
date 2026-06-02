# nexent-agent-runtime-sandbox

Nexent Agent Runtime Sandbox 镜像源文件。

## 包含

- Ubuntu 24.04
- OpenJDK 21 JDK-headless
- Gradle 8.5
- Maven 3.9.6
- Python 3.9 + pip + 基础包（requests, fastapi, numpy, pandas, pytest 等）
- SSH Server（端口 22/2223）

## 构建

```bash
docker build -t nexent/agent-runtime-sandbox:latest .
```

## 导出

```bash
docker save nexent/agent-runtime-sandbox:latest | gzip > nexent-agent-runtime-sandbox.tar.gz
```

## 使用

```bash
docker compose -f docker-compose.sandbox.yml up -d
ssh agent@localhost -p 2223  # password: agent123
```

## 镜像内工具

| 工具 | 版本 | 路径 |
|------|------|------|
| javac / java | OpenJDK 21 | `/usr/lib/jvm/java-21-openjdk-*/bin/` |
| gradle | 8.5 | `/opt/gradle-8.5/` |
| mvn | 3.9.6 | `/opt/apache-maven-3.9.6/` |
| python3 | 3.9 | `/usr/bin/python3.9` |
| pip3 | latest | `/usr/local/bin/pip3` |
