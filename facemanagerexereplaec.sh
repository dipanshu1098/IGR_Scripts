#!/bin/bash

# =========================================
# Define variables
# =========================================
FILE_PATH="/home/trisim-frs/Pictures/face_manager"
IP_RANGE=("10.73.25.50")
USER="nvidia"
PASSWORD="nvidia"
LOG_FILE="face_manager_deployment_log.txt"
SERVICE_NAME="i2vfacemanager.service"
REMOTE_DIR="/opt/i2v/face_manager"

# Arrays for tracking results
declare -a PINGABLE_IPS NON_PINGABLE_IPS SSH_SUCCESS_IPS SSH_FAILED_IPS
declare -a TRANSFER_SUCCESS_IPS TRANSFER_FAILED_IPS FILE_VERIFIED_IPS FILE_MISSING_IPS
declare -a SERVICE_STOPPED_IPS SERVICE_STOP_FAILED_IPS RENAME_SUCCESS_IPS RENAME_FAILED_IPS
declare -a COPY_SUCCESS_IPS COPY_FAILED_IPS PERMISSION_SUCCESS_IPS PERMISSION_FAILED_IPS
declare -a SERVICE_RESTARTED_IPS SERVICE_RESTART_FAILED_IPS FINAL_SERVICE_ACTIVE_IPS FINAL_SERVICE_INACTIVE_IPS

# =========================================
# Logging function
# =========================================
log_message() {
    local msg="$1"
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $msg" | tee -a "$LOG_FILE"
}

# =========================================
# Check sshpass installation
# =========================================
if ! command -v sshpass &>/dev/null; then
    log_message "sshpass not found. Installing..."
    sudo apt-get update >> "$LOG_FILE" 2>&1
    sudo apt-get install -y sshpass >> "$LOG_FILE" 2>&1
    if ! command -v sshpass &>/dev/null; then
        log_message "ERROR: sshpass installation failed. Exiting..."
        exit 1
    fi
    log_message "sshpass installed."
fi

# =========================================
# Check if local face_manager file exists
# =========================================
if [ ! -f "$FILE_PATH" ]; then
    log_message "ERROR: File not found at $FILE_PATH. Exiting..."
    exit 1
fi

# =========================================
# Ping check
# =========================================
log_message "Starting ping check..."
for ip in "${IP_RANGE[@]}"; do
    if ping -c 2 -W 1 "$ip" &>/dev/null; then
        log_message "SUCCESS: $ip reachable"
        PINGABLE_IPS+=("$ip")
    else
        log_message "FAILED: $ip unreachable"
        NON_PINGABLE_IPS+=("$ip")
    fi
done
log_message "Ping check complete."

# =========================================
# SSH test
# =========================================
log_message "Testing SSH connections..."
for ip in "${PINGABLE_IPS[@]}"; do
    if sshpass -p "$PASSWORD" ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 "$USER@$ip" "echo SSH_OK" &>/dev/null; then
        log_message "SUCCESS: SSH OK for $ip"
        SSH_SUCCESS_IPS+=("$ip")
    else
        log_message "FAILED: SSH FAILED for $ip"
        SSH_FAILED_IPS+=("$ip")
    fi
done

# =========================================
# File transfer
# =========================================
log_message "Transferring face_manager file..."
for ip in "${SSH_SUCCESS_IPS[@]}"; do
    if sshpass -p "$PASSWORD" scp -o StrictHostKeyChecking=no "$FILE_PATH" "$USER@$ip:/home/nvidia/Documents/" >> "$LOG_FILE" 2>&1; then
        log_message "SUCCESS: File copied to $ip"
        TRANSFER_SUCCESS_IPS+=("$ip")
    else
        log_message "FAILED: File transfer failed for $ip"
        TRANSFER_FAILED_IPS+=("$ip")
    fi
done

# =========================================
# Verify file on remote
# =========================================
log_message "Verifying file on remote machines..."
for ip in "${TRANSFER_SUCCESS_IPS[@]}"; do
    result=$(sshpass -p "$PASSWORD" ssh -o StrictHostKeyChecking=no "$USER@$ip" "[ -f /home/nvidia/Documents/face_manager ] && echo OK || echo FAIL")
    
    if [[ "$result" == "OK" ]]; then
        log_message "SUCCESS: File exists on $ip"
        FILE_VERIFIED_IPS+=("$ip")
    else
        log_message "FAILED: File missing on $ip"
        FILE_MISSING_IPS+=("$ip")
    fi
done

# =========================================
# Stop service
# =========================================
log_message "Stopping service on remote machines..."
for ip in "${FILE_VERIFIED_IPS[@]}"; do
    result=$(sshpass -p "$PASSWORD" ssh -o StrictHostKeyChecking=no "$USER@$ip" "
        echo '$PASSWORD' | sudo -S systemctl stop $SERVICE_NAME
        systemctl is-active $SERVICE_NAME
    ")

    if [[ "$result" == "inactive" ]]; then
        log_message "SUCCESS: Service stopped on $ip"
        SERVICE_STOPPED_IPS+=("$ip")
    else
        log_message "FAILED: Could not stop service on $ip"
        SERVICE_STOP_FAILED_IPS+=("$ip")
    fi
done

# =========================================
# Rename existing file
# =========================================
log_message "Renaming old face_manager..."
for ip in "${SERVICE_STOPPED_IPS[@]}"; do
    result=$(sshpass -p "$PASSWORD" ssh -o StrictHostKeyChecking=no "$USER@$ip" "
        if [ -f $REMOTE_DIR/face_manager ]; then
            echo '$PASSWORD' | sudo -S mv $REMOTE_DIR/face_manager $REMOTE_DIR/face_manager_old
        fi
        [ -f $REMOTE_DIR/face_manager_old ] && echo OK || echo NOFILE
    ")

    if [[ "$result" == "OK" || "$result" == "NOFILE" ]]; then
        log_message "SUCCESS: Rename step OK for $ip"
        RENAME_SUCCESS_IPS+=("$ip")
    else
        log_message "FAILED: Rename failed on $ip"
        RENAME_FAILED_IPS+=("$ip")
    fi
done

# =========================================
# Copy new file
# =========================================
log_message "Copying new file to remote machines..."
for ip in "${RENAME_SUCCESS_IPS[@]}"; do
    result=$(sshpass -p "$PASSWORD" ssh -o StrictHostKeyChecking=no "$USER@$ip" "
        echo '$PASSWORD' | sudo -S cp /home/nvidia/Documents/face_manager $REMOTE_DIR/
        [ -f $REMOTE_DIR/face_manager ] && echo OK || echo FAIL
    ")

    if [[ "$result" == "OK" ]]; then
        log_message "SUCCESS: File copied on $ip"
        COPY_SUCCESS_IPS+=("$ip")
    else
        log_message "FAILED: Copy failed on $ip"
        COPY_FAILED_IPS+=("$ip")
    fi
done

# =========================================
# Set permissions
# =========================================
log_message "Setting executable permissions..."
for ip in "${COPY_SUCCESS_IPS[@]}"; do
    result=$(sshpass -p "$PASSWORD" ssh -o StrictHostKeyChecking=no "$USER@$ip" "
        echo '$PASSWORD' | sudo -S chmod +x $REMOTE_DIR/face_manager
        [ -x $REMOTE_DIR/face_manager ] && echo OK || echo FAIL
    ")
    
    if [[ "$result" == "OK" ]]; then
        log_message "SUCCESS: Permission set on $ip"
        PERMISSION_SUCCESS_IPS+=("$ip")
    else
        log_message "FAILED: Permission setting failed on $ip"
        PERMISSION_FAILED_IPS+=("$ip")
    fi
done

# =========================================
# Restart service
# =========================================
log_message "Restarting service..."
for ip in "${PERMISSION_SUCCESS_IPS[@]}"; do
    result=$(sshpass -p "$PASSWORD" ssh -o StrictHostKeyChecking=no "$USER@$ip" "
        echo '$PASSWORD' | sudo -S systemctl restart $SERVICE_NAME
        systemctl is-active $SERVICE_NAME
    ")

    if [[ "$result" == "active" ]]; then
        log_message "SUCCESS: Service running on $ip"
        SERVICE_RESTARTED_IPS+=("$ip")
    else
        log_message "FAILED: Service restart failed on $ip"
        SERVICE_RESTART_FAILED_IPS+=("$ip")
    fi
done

# =========================================
# Final status check
# =========================================
log_message "Final status check..."
for ip in "${SERVICE_RESTARTED_IPS[@]}"; do
    final=$(sshpass -p "$PASSWORD" ssh -o StrictHostKeyChecking=no "$USER@$ip" "systemctl is-active $SERVICE_NAME")
    if [[ "$final" == "active" ]]; then
        FINAL_SERVICE_ACTIVE_IPS+=("$ip")
    else
        FINAL_SERVICE_INACTIVE_IPS+=("$ip")
    fi
done

# =========================================
# Summary
# =========================================
log_message "================ SUMMARY ================"
log_message "Ping OK: ${PINGABLE_IPS[*]}"
log_message "SSH OK: ${SSH_SUCCESS_IPS[*]}"
log_message "Transfer OK: ${TRANSFER_SUCCESS_IPS[*]}"
log_message "File Verified: ${FILE_VERIFIED_IPS[*]}"
log_message "Service Stopped: ${SERVICE_STOPPED_IPS[*]}"
log_message "Rename OK: ${RENAME_SUCCESS_IPS[*]}"
log_message "Copy OK: ${COPY_SUCCESS_IPS[*]}"
log_message "Permissions OK: ${PERMISSION_SUCCESS_IPS[*]}"
log_message "Service Restarted: ${SERVICE_RESTARTED_IPS[*]}"
log_message "Service Active: ${FINAL_SERVICE_ACTIVE_IPS[*]}"
log_message "========================================="
log_message "SUCCESS RATE: $(( ${#FINAL_SERVICE_ACTIVE_IPS[@]} * 100 / ${#IP_RANGE[@]} ))%"
