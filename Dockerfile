FROM ubuntu:24.04

LABEL maintainer="nexent"
LABEL description="Nexent Agent Runtime Sandbox - Ubuntu + Java 21 + Python 3.9 + SSH"

ENV DEBIAN_FRONTEND=noninteractive

# ============================================================
# 1. System packages + OpenJDK 21 (in Ubuntu 24.04 default repo)
# ============================================================
RUN apt-get update && apt-get install -y --no-install-recommends \
    curl \
    wget \
    git \
    vim \
    unzip \
    openssh-server \
    sudo \
    ca-certificates \
    openjdk-21-jdk-headless \
    && rm -rf /var/lib/apt/lists/* \
    && java -version

# ============================================================
# 1b. Gradle 8.5
# ============================================================
RUN wget -q https://services.gradle.org/distributions/gradle-8.5-bin.zip -O /tmp/gradle.zip \
    && unzip -q /tmp/gradle.zip -d /opt \
    && rm /tmp/gradle.zip \
    && ln -s /opt/gradle-8.5/bin/gradle /usr/local/bin/gradle \
    && gradle --version

# ============================================================
# 1c. Maven 3.9.6
# ============================================================
RUN wget -q https://archive.apache.org/dist/maven/maven-3/3.9.6/binaries/apache-maven-3.9.6-bin.tar.gz -O /tmp/maven.tar.gz \
    && tar xzf /tmp/maven.tar.gz -C /opt \
    && rm /tmp/maven.tar.gz \
    && ln -s /opt/apache-maven-3.9.6/bin/mvn /usr/local/bin/mvn \
    && mvn --version

# ============================================================
# 1d. Python 3.9 (from deadsnakes PPA) + pip + venv
# ============================================================
RUN apt-get update && apt-get install -y --no-install-recommends \
    software-properties-common \
    && add-apt-repository -y ppa:deadsnakes/ppa \
    && apt-get update && apt-get install -y --no-install-recommends \
    python3.9 \
    python3.9-venv \
    python3.9-dev \
    python3.9-distutils \
    && curl -sS https://bootstrap.pypa.io/pip/3.9/get-pip.py | python3.9 \
    && ln -sf /usr/bin/python3.9 /usr/local/bin/python3 \
    && ln -sf /usr/bin/python3.9 /usr/local/bin/python \
    && python3 --version \
    && rm -rf /var/lib/apt/lists/*

# Python基础包
RUN python3 -m pip install --no-cache-dir --ignore-installed --upgrade pip \
    && python3 -m pip install --no-cache-dir --retries 10 --timeout 120 --ignore-installed \
    requests \
    httpx \
    flask \
    fastapi \
    uvicorn \
    pydantic \
    numpy \
    pandas \
    pytest \
    pyyaml \
    jinja2 \
    beautifulsoup4 \
    aiohttp

# Auto-detect JAVA_HOME (works for both aarch64 and amd64)
RUN java_home=$(dirname $(dirname $(readlink -f $(which java)))) \
    && echo "Detected JAVA_HOME: $java_home" \
    && echo "export JAVA_HOME=$java_home" >> /etc/profile.d/java.sh
# Fallback default (will be overridden by entrypoint)
ENV JAVA_HOME=/usr/lib/jvm/java-21-openjdk-arm64
ENV PATH="${JAVA_HOME}/bin:${PATH}"

# ============================================================
# 2. SSH configuration
# ============================================================
RUN mkdir -p /run/sshd \
    && mkdir -p /root/.ssh \
    && chmod 700 /root/.ssh

RUN sed -i 's/#PermitRootLogin.*/PermitRootLogin yes/' /etc/ssh/sshd_config \
    && sed -i 's/#PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config \
    && sed -i 's/#PubkeyAuthentication.*/PubkeyAuthentication yes/' /etc/ssh/sshd_config

# Session timeout: 60 minutes
RUN echo "" >> /etc/ssh/sshd_config \
    && echo "# Nexent Agent Runtime - Session timeout (60 min)" >> /etc/ssh/sshd_config \
    && echo "ClientAliveInterval 300" >> /etc/ssh/sshd_config \
    && echo "ClientAliveCountMax 12" >> /etc/ssh/sshd_config

# ============================================================
# 3. Workspace & app directories
# ============================================================
RUN mkdir -p /opt/agent-runtime/libs \
    && mkdir -p /opt/agent-runtime/config \
    && mkdir -p /opt/agent-runtime/logs \
    && mkdir -p /opt/agent-runtime/workspace

# ============================================================
# 4. Non-root user for skill execution
# ============================================================
RUN groupadd -r agent \
    && useradd -r -m -g agent -s /bin/bash agent \
    && echo "agent ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers \
    && mkdir -p /home/agent/.ssh \
    && chown -R agent:agent /home/agent/.ssh \
    && chmod 700 /home/agent/.ssh \
    && chown -R agent:agent /opt/agent-runtime/workspace

# ============================================================
# 5. Entrypoint
# ============================================================
COPY entrypoint.sh /opt/entrypoint.sh
RUN chmod +x /opt/entrypoint.sh

ENV SSH_USERNAME=agent
ENV SSH_PASSWORD=agent123
ENV JAR_PATH=""
ENV JAR_ARGS=""
ENV JAVA_OPTS="-Xms256m -Xmx1024m"

EXPOSE 22 8080

WORKDIR /opt/agent-runtime

ENTRYPOINT ["/opt/entrypoint.sh"]
