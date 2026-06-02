#!/bin/bash
set -e

# ============================================================
# Nexent Agent Runtime Sandbox - Entrypoint
# ============================================================

echo "=== Nexent Agent Runtime Sandbox Starting ==="

# --- Fix JAVA_HOME for actual architecture ---
export JAVA_HOME=$(dirname $(dirname $(readlink -f $(which java))))
export PATH="${JAVA_HOME}/bin:${PATH}"
echo "JAVA_HOME=${JAVA_HOME}"
java -version

# --- Configure SSH user ---
SSH_USER="${SSH_USERNAME:-agent}"
SSH_PASS="${SSH_PASSWORD:-agent123}"

if id "$SSH_USER" &>/dev/null; then
    echo "Setting password for user: $SSH_USER"
    echo "$SSH_USER:$SSH_PASS" | chpasswd
else
    echo "Creating user: $SSH_USER"
    useradd -m -s /bin/bash "$SSH_USER"
    echo "$SSH_USER:$SSH_PASS" | chpasswd
    usermod -aG sudo "$SSH_USER" 2>/dev/null || true
fi

# Ensure workspace ownership
chown -R "$SSH_USER:$SSH_USER" /opt/agent-runtime/workspace 2>/dev/null || true

# --- SSH host keys (generate if missing) ---
if [ ! -f /etc/ssh/ssh_host_rsa_key ]; then
    ssh-keygen -t rsa -f /etc/ssh/ssh_host_rsa_key -N "" -q
fi
if [ ! -f /etc/ssh/ssh_host_ed25519_key ]; then
    ssh-keygen -t ed25519 -f /etc/ssh/ssh_host_ed25519_key -N "" -q
fi

# --- Authorized keys from mounted volume ---
if [ -d /opt/ssh-keys ]; then
    for key_file in /opt/ssh-keys/*.pub; do
        if [ -f "$key_file" ]; then
            cat "$key_file" >> /root/.ssh/authorized_keys
            if id "$SSH_USER" &>/dev/null; then
                mkdir -p /home/"$SSH_USER"/.ssh
                cat "$key_file" >> /home/"$SSH_USER"/.ssh/authorized_keys
                chown -R "$SSH_USER":"$SSH_USER" /home/"$SSH_USER"/.ssh
            fi
        fi
    done
    chmod 600 /root/.ssh/authorized_keys 2>/dev/null || true
    chmod 600 /home/"$SSH_USER"/.ssh/authorized_keys 2>/dev/null || true
fi

# --- Start SSH daemon ---
echo "Starting SSH daemon on port 22..."
/usr/sbin/sshd

echo "SSH ready - connect as $SSH_USER@<host>:22"

# --- Optionally start JAR ---
if [ -n "$JAR_PATH" ] && [ -f "$JAR_PATH" ]; then
    echo "Starting Java application: $JAR_PATH"
    echo "JAVA_OPTS: $JAVA_OPTS"
    echo "JAR_ARGS: $JAR_ARGS"
    java $JAVA_OPTS -jar "$JAR_PATH" $JAR_ARGS &
    APP_PID=$!
    echo "Java application started (PID: $APP_PID)"
else
    echo "No JAR_PATH specified or file not found, running in SSH-only mode"
fi

# --- Keep container alive ---
wait
