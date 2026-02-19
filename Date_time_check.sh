#!/bin/bash

# ================== CONFIGURATION ==================
IP_RANGE=(
"10.17.2.50"
"10.0.2.50"
"10.8.89.50"
"10.37.9.50"
"10.49.145.82"
"10.24.33.114"
"10.24.73.50"
"10.42.3.178"
"10.20.25.50"
"10.31.17.50"
"10.73.2.50"
"10.34.33.146"
"10.8.33.50"
"10.14.33.50"
"10.42.57.60"
"10.39.9.50"
"10.73.25.50"
"10.71.17.114"
"10.37.49.60"
"10.29.3.82"
"10.24.129.50"
"10.29.49.50"
"10.47.3.115"

)
  # Add multiple IPs if needed
USER="nvidia"
PASSWORD="nvidia"
LOG_FILE="remote_datetime_log.txt"

TIME_DIFF_LIMIT=$((24 * 60 * 60))   # 1 day in seconds

SUCCESS_IPS=()
FAILED_IPS=()
TIME_MISMATCH_IPS=()
# ===================================================

# Log function
log_message() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

# SSH execution function
execute_remote() {
    local ip=$1
    local cmd=$2
    sshpass -p "$PASSWORD" ssh \
        -o StrictHostKeyChecking=no \
        -o ConnectTimeout=10 \
        "$USER@$ip" "$cmd" 2>> "$LOG_FILE"
}

# Per-host function
check_datetime_diff() {
    local ip=$1
    log_message "Connecting to $ip"

    # Ping check
    if ! ping -c 1 -W 2 "$ip" &>/dev/null; then
        log_message "Host $ip not reachable"
        FAILED_IPS+=("$ip")
        return 1
    fi

    # Get remote epoch time
    REMOTE_EPOCH=$(execute_remote "$ip" "date +%s")
    REMOTE_HUMAN=$(execute_remote "$ip" "date '+%Y-%m-%d %H:%M:%S (%Z)'")

    if [ -z "$REMOTE_EPOCH" ]; then
        log_message "Failed to fetch time from $ip"
        FAILED_IPS+=("$ip")
        return 1
    fi

    # Local epoch time
    LOCAL_EPOCH=$(date +%s)

    # Absolute time difference
    DIFF=$(( LOCAL_EPOCH > REMOTE_EPOCH ? LOCAL_EPOCH - REMOTE_EPOCH : REMOTE_EPOCH - LOCAL_EPOCH ))

    # Log details
    log_message "[$ip] Remote Time: $REMOTE_HUMAN | Diff: $((DIFF / 3600)) hours"

    if [ "$DIFF" -gt "$TIME_DIFF_LIMIT" ]; then
        echo "⛔ TIME MISMATCH (>1 day) → IP: $ip | Diff: $((DIFF / 3600)) hours"
        TIME_MISMATCH_IPS+=("$ip")
    else
        SUCCESS_IPS+=("$ip")
    fi
}

# ================== MAIN ==================
log_message "Starting remote date & time comparison"

for ip in "${IP_RANGE[@]}"; do
    check_datetime_diff "$ip"
    echo "----------------------------------------------" | tee -a "$LOG_FILE"
done

# ================== SUMMARY ==================
echo ""
echo "========== SUMMARY =========="
echo "TIME MISMATCH (>1 DAY) IPs (${#TIME_MISMATCH_IPS[@]}): ${TIME_MISMATCH_IPS[*]}"
echo "SUCCESS (TIME OK) IPs (${#SUCCESS_IPS[@]}): ${SUCCESS_IPS[*]}"
echo "FAILED IPs (${#FAILED_IPS[@]}): ${FAILED_IPS[*]}"
echo "============================="
echo ""

log_message "Time comparison completed. Check $LOG_FILE"
