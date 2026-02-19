#!/bin/bash

# Define variables
IP_RANGE=("10.71.17.114" "10.71.17.115" "10.71.17.116")  # Example IPs
USER="nvidia"
PASSWORD="nvidia"
LOG_FILE="script_log.txt"
FILE_TO_CREATE="abc.txt"
TARGET_DIR="Downloads"  # Relative to user's home directory

# Initialize report files
NON_PINGABLE_IPS="non_pingable_ips.txt"
FILE_CREATION_FAILED_IPS="file_creation_failed_ips.txt"
> "$NON_PINGABLE_IPS"
> "$FILE_CREATION_FAILED_IPS"

# Function to log messages with timestamps
log_message() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

# Check if sshpass is installed, if not, install it
if ! command -v sshpass &> /dev/null; then
    log_message "sshpass is not installed. Installing sshpass..."
    sudo apt-get update && sudo apt-get install -y sshpass >> "$LOG_FILE" 2>&1
    if ! command -v sshpass &> /dev/null; then
        log_message "Failed to install sshpass. Exiting..."
        exit 1
    else
        log_message "sshpass installed successfully."
    fi
fi

# Function to ping an IP address
ping_ip() {
    local ip=$1
    if ping -c 1 -W 1 "$ip" &> /dev/null; then
        return 0  # Success
    else
        return 1  # Failure
    fi
}

# Function to create file and verify its existence
create_and_verify_file() {
    local ip=$1
    log_message "Attempting to create $FILE_TO_CREATE on $ip in ~/$TARGET_DIR/"
    
    # Command to create directory (if needed) and file
    CMD="mkdir -p ~/$TARGET_DIR && touch ~/$TARGET_DIR/$FILE_TO_CREATE && ls ~/$TARGET_DIR/$FILE_TO_CREATE"
    
    if sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "$CMD" >> "$LOG_FILE" 2>&1; then
        log_message "Successfully created and verified $FILE_TO_CREATE on $ip"
        return 0
    else
        log_message "Failed to create or verify $FILE_TO_CREATE on $ip"
        echo "$ip" >> "$FILE_CREATION_FAILED_IPS"
        return 1
    fi
}

# Main execution
log_message "Starting script execution with ${#IP_RANGE[@]} IP addresses"

for ip in "${IP_RANGE[@]}"; do
    log_message "Processing IP: $ip"
    
    # Step 1: Ping check
    if ping_ip "$ip"; then
        log_message "$ip is reachable via ping"
        
        # Step 2: Create and verify file
        if create_and_verify_file "$ip"; then
            log_message "File operations completed successfully on $ip"
        else
            log_message "File operations failed on $ip"
        fi
    else
        log_message "$ip is NOT reachable via ping"
        echo "$ip" >> "$NON_PINGABLE_IPS"
    fi
    
    log_message "--------------------------------"
done

# Generate summary report
log_message "Script execution completed"
log_message "Summary:"
log_message "Total IPs processed: ${#IP_RANGE[@]}"
log_message "Non-pingable IPs: $(wc -l < "$NON_PINGABLE_IPS") (listed in $NON_PINGABLE_IPS)"
log_message "IPs with file creation failures: $(wc -l < "$FILE_CREATION_FAILED_IPS") (listed in $FILE_CREATION_FAILED_IPS)"
