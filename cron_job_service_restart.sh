#!/bin/bash

# Define variables
IP_RANGE=("10.8.89.50")   # Add your target IPs here
USER="nvidia"
PASSWORD="nvidia"
LOG_FILE="cron_setup_log.txt"

SUCCESS_IPS=()
FAILED_IPS=()

# Script 1: RAM Monitor + Restart Service
SCRIPT_NAME1="restart_service.sh"
SCRIPT_CONTENT1='#!/bin/bash

# Threshold in GB
THRESHOLD_GB=6.3

# Service to restart
SERVICE="i2v_analytic_server_gpu.service"

# Read memory values from /proc/meminfo (in kB)
MemTotal=$(awk '"'"'/MemTotal/ {print $2}'"'"' /proc/meminfo)
MemFree=$(awk '"'"'/MemFree/ {print $2}'"'"' /proc/meminfo)
Buffers=$(awk '"'"'/Buffers/ {print $2}'"'"' /proc/meminfo)
Cached=$(awk '"'"'/^Cached/ {print $2}'"'"' /proc/meminfo)

# Calculate used memory: same as jtop/htop
UsedKB=$((MemTotal - MemFree - Buffers - Cached))

# Convert to GB
UsedGB=$(echo "scale=2; $UsedKB/1024/1024" | bc)

# Restart service when threshold reached
if (( $(echo "$UsedGB >= $THRESHOLD_GB" | bc -l) )); then
    logger "RAM High: ${UsedGB}GB >= ${THRESHOLD_GB}GB → Restarting $SERVICE"
    echo "nvidia" | sudo -S systemctl restart "$SERVICE"
fi
'

# Script 2: Daily 1 AM Restart Services
SCRIPT_NAME2="1_AM_restart.sh"
SCRIPT_CONTENT2='#!/bin/bash
# Restart specific services at 1 AM
echo "nvidia" | sudo -S systemctl restart rabbitmq-server.service
echo "nvidia" | sudo -S systemctl restart i2v_analytic_server_gpu.service
echo "nvidia" | sudo -S systemctl restart i2vfacemanager.service
'

# Function to log messages
log_message() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

execute_remote() {
    local ip=$1
    local cmd=$2
    sshpass -p "$PASSWORD" ssh -o StrictHostKeyChecking=no -o ConnectTimeout=10 "$USER@$ip" "$cmd" 2>> "$LOG_FILE"
}

setup_host() {
    local ip=$1
    log_message "Setting up host: $ip"

    if ! ping -c 1 -W 2 "$ip" &> /dev/null; then
        log_message "Host $ip not reachable. Skipping..."
        return 1
    fi

    log_message "Creating scripts on $ip"

    # Create RAM script
    execute_remote "$ip" "cat > /home/nvidia/$SCRIPT_NAME1 << 'EOF'
$SCRIPT_CONTENT1
EOF"

    execute_remote "$ip" "chmod +x /home/nvidia/$SCRIPT_NAME1"

    # Create 1 AM restart script
    execute_remote "$ip" "cat > /home/nvidia/$SCRIPT_NAME2 << 'EOF'
$SCRIPT_CONTENT2
EOF"

    execute_remote "$ip" "chmod +x /home/nvidia/$SCRIPT_NAME2"

    if [ $? -eq 0 ]; then
        log_message "Adding cron jobs to $ip"

        # RAM restart script → every 1 hour
        execute_remote "$ip" "(crontab -l 2>/dev/null | grep -v '$SCRIPT_NAME1'; echo '0 * * * * /home/nvidia/$SCRIPT_NAME1') | crontab -"

        # 1 AM restart script → every day at 01:00
        execute_remote "$ip" "(crontab -l 2>/dev/null | grep -v '$SCRIPT_NAME2'; echo '0 1 * * * /home/nvidia/$SCRIPT_NAME2') | crontab -"

        log_message "Verifying setup on $ip"

        execute_remote "$ip" "ls -la /home/nvidia/$SCRIPT_NAME1"
        execute_remote "$ip" "ls -la /home/nvidia/$SCRIPT_NAME2"

        execute_remote "$ip" "crontab -l | grep $SCRIPT_NAME1"
        execute_remote "$ip" "crontab -l | grep $SCRIPT_NAME2"

        log_message "Testing both scripts on $ip"
        execute_remote "$ip" "/home/nvidia/$SCRIPT_NAME1"
        execute_remote "$ip" "/home/nvidia/$SCRIPT_NAME2"

        log_message "Successfully set up $ip"
        return 0
    else
        log_message "Failed to set up $ip"
        return 1
    fi
}

log_message "Starting cron job setup"

success_count=0
fail_count=0

for ip in "${IP_RANGE[@]}"; do
    if setup_host "$ip"; then
        SUCCESS_IPS+=("$ip")
        ((success_count++))
    else
        FAILED_IPS+=("$ip")
        ((fail_count++))
    fi
    echo "--------------------------------------------------" >> "$LOG_FILE"
done

log_message "Setup complete. Success: $success_count, Failed: $fail_count"

echo ""
echo "========== SUMMARY =========="
echo "SUCCESS IPs (${success_count}): ${SUCCESS_IPS[*]}"
echo "FAILED IPs (${fail_count}): ${FAILED_IPS[*]}"
echo "============================="
echo ""

log_message "Check $LOG_FILE for logs"
