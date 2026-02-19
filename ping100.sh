#!/bin/bash

# Define variables
IP_RANGE=("10.0.2.50"
"10.37.9.50"
"10.42.57.60"
"10.31.17.50"
"10.8.33.50"
"10.20.25.50"
"10.24.73.50"
"10.17.2.50"
"10.42.3.178"
"10.37.49.60"
"10.71.17.114"
"10.14.33.50"
"10.29.3.82"
"10.24.129.50"
"10.47.3.115"
"10.29.49.50"
"10.17.2.50"
"10.0.2.50"
"10.37.9.50"
"10.24.33.114"
"10.24.73.50"
"10.42.3.178"
"10.20.25.50"
"10.31.17.50"
"10.34.33.146"
"10.8.33.50"
"10.14.33.50"
"10.42.57.60"
"10.71.17.114"
"10.37.49.60"
"10.29.3.82"
"10.24.129.50"
"10.29.49.50"
"10.47.3.115"


)  # Example IPs (modify as needed)
LOG_FILE="ping_check_log.txt"

# Function to log messages with timestamps
log_message() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

# Initialize counters
REACHABLE_IPS=()
UNREACHABLE_IPS=()

log_message "Starting ping check for ${#IP_RANGE[@]} IPs..."

# Loop through each IP and check ping
for ip in "${IP_RANGE[@]}"; do
    log_message "Checking ping for $ip..."
    if ping -c 2 -W 1 "$ip" &> /dev/null; then
        log_message "✅ $ip is reachable."
        REACHABLE_IPS+=("$ip")
    else
        log_message "❌ $ip is unreachable."
        UNREACHABLE_IPS+=("$ip")
    fi
done

# Print summary
log_message "--------------------------------"
log_message "Ping Check Summary:"
log_message "Total IPs checked: ${#IP_RANGE[@]}"
log_message "Reachable IPs (${#REACHABLE_IPS[@]}): ${REACHABLE_IPS[*]}"
log_message "Unreachable IPs (${#UNREACHABLE_IPS[@]}): ${UNREACHABLE_IPS[*]}"
log_message "--------------------------------"

# Exit with status (0 if all reachable, 1 if any unreachable)
if [ ${#UNREACHABLE_IPS[@]} -eq 0 ]; then
    log_message "✅ All IPs are reachable."
    exit 0
else
    log_message "⚠️  Some IPs are unreachable. Check connectivity."
    exit 1
fi
