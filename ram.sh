#!/bin/bash

# Define variables
IP_LIST=("10.14.81.60" "10.58.33.82" "10.29.3.82" "10.24.129.50" "10.37.49.60" "10.58.2.50" "10.29.49.50" "10.73.113.50" "10.71.17.114" "10.47.3.115" "10.14.89.82" "10.63.17.50" "10.60.33.50"
) # Add all your IPs here
USER="nvidia"
PASSWORD="nvidia"
LOG_FILE="ram_check.txt"
THRESHOLD_GB=6
HIGH_RAM_COUNT=0
TIMEOUT_SEC=10  # SSH timeout in seconds

# Arrays to track results
HIGH_RAM_IPS=()
UNREACHABLE_IPS=()
INVALID_DATA_IPS=()

# Function to log messages with timestamps
log_message() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

# Check if sshpass is installed
if ! command -v sshpass &> /dev/null; then
    log_message "sshpass is not installed. Installing sshpass..."
    sudo apt-get update && sudo apt-get install -y sshpass >> "$LOG_FILE" 2>&1
    if ! command -v sshpass &> /dev/null; then
        log_message "Failed to install sshpass. Exiting..."
        exit 1
    fi
fi

# Function to check RAM usage on remote server
check_ram_usage() {
    local ip=$1
    log_message "Checking RAM usage on $ip..."
    
    # Get RAM info with timeout
    ram_info=$(timeout $TIMEOUT_SEC sshpass -p "$PASSWORD" ssh -o 'ConnectTimeout=5' -o 'StrictHostKeyChecking=no' "$USER@$ip" \
        "free -k | awk '/Mem:/ {print \$2,\$3}'" 2>/dev/null)
    
    # Check if SSH failed
    if [ $? -ne 0 ]; then
        log_message "ERROR: Could not connect to $ip (SSH failed or timed out)"
        UNREACHABLE_IPS+=("$ip")
        return 1
    fi
    
    # Check if we got valid data
    if [[ -z "$ram_info" || ! "$ram_info" =~ ^[0-9]+\ [0-9]+$ ]]; then
        log_message "ERROR: Invalid RAM data received from $ip"
        INVALID_DATA_IPS+=("$ip")
        return 1
    fi
    
    total_kb=$(echo "$ram_info" | awk '{print $1}')
    used_kb=$(echo "$ram_info" | awk '{print $2}')
    
    # Convert KB to GB (with error handling)
    total_gb=$(echo "scale=2; $total_kb / 1024 / 1024" | bc 2>/dev/null || echo 0)
    used_gb=$(echo "scale=2; $used_kb / 1024 / 1024" | bc 2>/dev/null || echo 0)
    
    # Validate numeric results
    if ! [[ "$total_gb" =~ ^[0-9.]+$ ]] || ! [[ "$used_gb" =~ ^[0-9.]+$ ]]; then
        log_message "ERROR: Invalid numeric conversion for $ip (Total: $total_gb GB, Used: $used_gb GB)"
        INVALID_DATA_IPS+=("$ip")
        return 1
    fi
    
    log_message "$ip - Total RAM: ${total_gb}GB, Used RAM: ${used_gb}GB"
    
    # Compare with threshold (using bc for floating point comparison)
    if (( $(echo "$used_gb > $THRESHOLD_GB" | bc -l 2>/dev/null) )); then
        log_message "WARNING: $ip has RAM usage exceeding ${THRESHOLD_GB}GB (${used_gb}GB used)"
        HIGH_RAM_IPS+=("$ip")
        ((HIGH_RAM_COUNT++))
    else
        log_message "$ip has normal RAM usage (${used_gb}GB used)"
    fi
}

# Main execution
log_message "Starting RAM check on ${#IP_LIST[@]} servers with threshold ${THRESHOLD_GB}GB"

# Check RAM usage on all servers
for ip in "${IP_LIST[@]}"; do
    check_ram_usage "$ip" &
done
wait

# Print summary
log_message "--------------------------------"
log_message "RAM CHECK SUMMARY:"
log_message "Total servers checked: ${#IP_LIST[@]}"
log_message "Servers exceeding ${THRESHOLD_GB}GB RAM: $HIGH_RAM_COUNT"
if [ "$HIGH_RAM_COUNT" -gt 0 ]; then
    log_message "List of servers with high RAM usage:"
    for ip in "${HIGH_RAM_IPS[@]}"; do
        log_message " - $ip"
    done
fi

log_message "Unreachable servers: ${#UNREACHABLE_IPS[@]}"
if [ "${#UNREACHABLE_IPS[@]}" -gt 0 ]; then
    for ip in "${UNREACHABLE_IPS[@]}"; do
        log_message " - $ip"
    done
fi

log_message "Servers with invalid data: ${#INVALID_DATA_IPS[@]}"
if [ "${#INVALID_DATA_IPS[@]}" -gt 0 ]; then
    for ip in "${INVALID_DATA_IPS[@]}"; do
        log_message " - $ip"
    done
fi

log_message "Check $LOG_FILE for details."
