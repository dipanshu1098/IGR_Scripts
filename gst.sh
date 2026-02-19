#!/bin/bash

# Define variables
TARGET_PATH="/opt/nvidia/deepstream/deepstream-6.3/lib/gst-plugins"  # Target directory
IP_RANGE=("10.58.33.82"
)  # Target IPs
USER="nvidia"
PASSWORD="nvidia"
LOG_FILE="nested_folders_report.txt"

# Function to log messages with timestamps
log_message() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

# Check if sshpass is installed
if ! command -v sshpass &> /dev/null; then
    log_message "Installing sshpass..."
    sudo apt-get update && sudo apt-get install -y sshpass >> "$LOG_FILE" 2>&1 || {
        log_message "Failed to install sshpass. Exiting."
        exit 1
    }
fi

# Initialize variables
TOTAL_IPS=${#IP_RANGE[@]}

PROCESSED_IPS=0
NESTED_FOLDER_IPS=0
IPS_WITH_NESTED_FOLDERS=()
NON_PINGABLE_IPS=()
REACHABLE_IPS=()

log_message "Starting nested gst-plugins folder check on ${TOTAL_IPS} devices."

for ip in "${IP_RANGE[@]}"; do
    log_message "Checking IP: $ip"
    
    # First check if IP is pingable
    if ping -c 1 -W 1 "$ip" &> /dev/null; then
        log_message "IP $ip is reachable"
        REACHABLE_IPS+=("$ip")
        
        # Check if target path exists
        if sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "[ -d '$TARGET_PATH' ]"; then
            log_message "Target path exists on $ip"
            
            # Check for nested gst-plugins folders
            NESTED_COUNT=$(sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "find '$TARGET_PATH' -type d -name 'gst-plugins' | wc -l")
            
            # We subtract 1 to exclude the main gst-plugins folder itself
            ACTUAL_NESTED=$((NESTED_COUNT - 1))
            
            if [ "$ACTUAL_NESTED" -gt 0 ]; then
                log_message "Found $ACTUAL_NESTED nested gst-plugins folder(s) on $ip"
                ((NESTED_FOLDER_IPS++))
                IPS_WITH_NESTED_FOLDERS+=("$ip")
                
                # Get the full paths of nested folders for reporting
                NESTED_PATHS=$(sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "find '$TARGET_PATH' -type d -name 'gst-plugins' | grep -v '^$TARGET_PATH$'")
                log_message "Nested folder paths:"
                while IFS= read -r path; do
                    log_message "  $path"
                done <<< "$NESTED_PATHS"
            else
                log_message "No nested gst-plugins folders found on $ip"
            fi
            
            ((PROCESSED_IPS++))
        else
            log_message "Error: Target path $TARGET_PATH does not exist on $ip"
        fi
    else
        log_message "IP $ip is not pingable - skipping"
        NON_PINGABLE_IPS+=("$ip")
    fi
    
    log_message "--------------------------------"
done

# Generate summary report
log_message "========== NESTED FOLDER REPORT =========="
log_message "Total IPs in range: $TOTAL_IPS"
log_message "Reachable IPs: ${#REACHABLE_IPS[@]}"
log_message "Non-pingable IPs: ${#NON_PINGABLE_IPS[@]}"
log_message "IPs with nested gst-plugins folders: $NESTED_FOLDER_IPS"
log_message ""
log_message "IP addresses with nested gst-plugins folders:"
for nested_ip in "${IPS_WITH_NESTED_FOLDERS[@]}"; do
    log_message "$nested_ip"
done

log_message ""
log_message "Non-pingable IP addresses:"
for non_ping_ip in "${NON_PINGABLE_IPS[@]}"; do
    log_message "$non_ping_ip"
done

log_message "=========================================="
log_message "Detailed report saved to $LOG_FILE"
