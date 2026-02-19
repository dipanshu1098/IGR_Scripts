#!/bin/bash

# =========================================
# Define variables
# =========================================
FILE1_PATH="/home/trisim-frs/Pictures/i2v_analytic_server.deb"
IP_RANGE=("10.73.2.50")

  # Target IPs
USER="nvidia"
PASSWORD="nvidia"
LOG_FILE="script_log1.txt"
SUCCESS_COUNT=0
FAIL_COUNT=0

# Variables to track IPs at different stages
declare -a FILE_SIZE_CORRECT_IPS
declare -a FILE_SIZE_MISMATCH_IPS
declare -a INSTALLATION_SUCCESS_IPS
declare -a INSTALLATION_FAILED_IPS
declare -a SERVICE_ACTIVE_IPS
declare -a SERVICE_INACTIVE_IPS
declare -a FOLDER_CREATED_IPS
declare -a FOLDER_MISSING_IPS
declare -a BACKUP_SUCCESS_IPS
declare -a BACKUP_FAILED_IPS
declare -a UNINSTALL_SUCCESS_IPS
declare -a UNINSTALL_FAILED_IPS
declare -a CLEANUP_SUCCESS_IPS
declare -a CLEANUP_FAILED_IPS
declare -a RESTORE_SUCCESS_IPS
declare -a RESTORE_FAILED_IPS

# =========================================
# Logging function
# =========================================
log_message() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

# =========================================
# Check sshpass
# =========================================
if ! command -v sshpass &> /dev/null; then
    log_message "sshpass is not installed. Installing..."
    sudo apt-get update && sudo apt-get install -y sshpass >> "$LOG_FILE" 2>&1
    if ! command -v sshpass &> /dev/null; then
        log_message "Failed to install sshpass. Exiting..."
        exit 1
    else
        log_message "sshpass installed successfully."
    fi
fi

# =========================================
# Calculate local deb size
# =========================================
SIZE_FILE1=$(stat -c%s "$FILE1_PATH")
EXPECTED_SIZE=1019000000  # 1019MB in bytes (adjust as needed)
log_message "Local file size: $(basename "$FILE1_PATH") = $SIZE_FILE1 bytes (Expected: $EXPECTED_SIZE bytes)"

# =========================================
# Function: check if file exists remotely
# =========================================
check_file_exist() {
    local ip=$1
    local file1=$(basename "$FILE1_PATH")
    sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "
        if [ -f \"/home/nvidia/Documents/$file1\" ]; then
            echo 'File already exists.'
        else
            echo 'File does not exist.'
        fi
    "
}

# =========================================
# Backup user_data and cleanup old packages
# =========================================
log_message "Starting backup of user_data from /opt/i2v/analytic_server_gpu to Documents..."
for ip in "${IP_RANGE[@]}"; do
    log_message "Processing $ip..."
    BACKUP_RESULT=$(sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "
        if [ -d /opt/i2v/analytic_server_gpu/user_data ]; then
            echo '$PASSWORD' | sudo -S cp -r /opt/i2v/analytic_server_gpu/user_data /home/nvidia/Documents/ 2>/dev/null && \
            echo 'SUCCESS: Backup completed on $ip' || echo 'FAILED: Backup failed on $ip'
        else
            echo 'SKIPPED: No user_data folder on $ip'
        fi

        rm -f /home/nvidia/Documents/i2v_analytics_*.deb
        echo 'Old deb packages removed from Documents on $ip'
    " 2>&1)
    
    if echo "$BACKUP_RESULT" | grep -q "SUCCESS"; then
        log_message "Backup successful on $ip"
        BACKUP_SUCCESS_IPS+=("$ip")
    elif echo "$BACKUP_RESULT" | grep -q "FAILED"; then
        log_message "Backup failed on $ip"
        BACKUP_FAILED_IPS+=("$ip")
    else
        log_message "No backup needed on $ip"
    fi
done
log_message "Backup and cleanup completed on all servers."

# =========================================
# Uninstall old packages
# =========================================
log_message "Starting uninstallation of old i2v packages..."

for ip in "${IP_RANGE[@]}"; do
    log_message "Uninstalling on $ip..."
    UNINSTALL_RESULT=$(sshpass -p "$PASSWORD" ssh -o StrictHostKeyChecking=no "$USER@$ip" "
        echo '$PASSWORD' | sudo -S apt-get remove --purge -y i2v-analytics-gpu 2>&1 && \
        echo '$PASSWORD' | sudo -S apt-get autoremove -y 2>&1 && \
        echo 'UNINSTALL_SUCCESS' || echo 'UNINSTALL_FAILED'
    " 2>&1)
    
    if echo "$UNINSTALL_RESULT" | grep -q "UNINSTALL_SUCCESS"; then
        log_message "Uninstallation successful on $ip"
        UNINSTALL_SUCCESS_IPS+=("$ip")
    else
        log_message "Uninstallation failed on $ip"
        UNINSTALL_FAILED_IPS+=("$ip")
    fi
done

log_message "Uninstallation completed on all servers."

# =========================================
# Remove old folders
# =========================================
log_message "Starting folder cleanup..."
for ip in "${IP_RANGE[@]}"; do
    log_message "Removing /opt/i2v and /opt/nvidia/deepstream on $ip..."
    CLEANUP_RESULT=$(sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "
        echo '$PASSWORD' | sudo -S rm -rf /opt/i2v/analytic_server_gpu /opt/nvidia/deepstream 2>&1 && \
        echo 'CLEANUP_SUCCESS' || echo 'CLEANUP_FAILED'
    " 2>&1)
    
    if echo "$CLEANUP_RESULT" | grep -q "CLEANUP_SUCCESS"; then
        log_message "Cleanup successful on $ip"
        CLEANUP_SUCCESS_IPS+=("$ip")
    else
        log_message "Cleanup failed on $ip"
        CLEANUP_FAILED_IPS+=("$ip")
    fi
done
log_message "Folder cleanup completed."

# =========================================
# Clear cache
# =========================================
log_message "Starting cache cleanup..."
for ip in "${IP_RANGE[@]}"; do
    log_message "Cleaning cache on $ip..."
    CACHE_RESULT=$(sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "
        echo '$PASSWORD' | sudo -S rm -f ~/.cache/gstreamer-1.0/registry.aarch64.bin 2>&1 && \
        echo 'CACHE_CLEAN_SUCCESS' || echo 'CACHE_CLEAN_FAILED'
    " 2>&1)
    
    if echo "$CACHE_RESULT" | grep -q "CACHE_CLEAN_SUCCESS"; then
        log_message "Cache cleanup successful on $ip"
    else
        log_message "Cache cleanup failed on $ip"
    fi
done
log_message "Cache cleanup completed."

# =========================================
# File transfer (only FILE1)
# =========================================
log_message "Starting file transfer of $(basename "$FILE1_PATH")..."
for ip in "${IP_RANGE[@]}"; do
    if [[ $(check_file_exist "$ip") == "File already exists." ]]; then
        log_message "File already exists on $ip. Skipping transfer."
    else
        log_message "Transferring ${FILE1_PATH} to ${ip}:/home/nvidia/Documents/"
        sshpass -p "$PASSWORD" scp -o 'StrictHostKeyChecking=no' "$FILE1_PATH" "$USER@$ip":/home/nvidia/Documents/ >> "$LOG_FILE" 2>&1
        if [ $? -eq 0 ]; then
            log_message "File transfer successful to $ip"
        else
            log_message "File transfer failed to $ip"
        fi
    fi
done
log_message "File transfer completed."

# =========================================
# Verify remote file size
# =========================================
log_message "Verifying transferred file sizes on all servers..."
for ip in "${IP_RANGE[@]}"; do
    log_message "Verifying transferred file on $ip..."
    SIZE_REMOTE1=$(sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "stat -c%s /home/nvidia/Documents/$(basename "$FILE1_PATH")" 2>/dev/null || echo "0")
    
    if [[ "$SIZE_FILE1" -eq "$SIZE_REMOTE1" ]]; then
        log_message "File size verified on $ip. Local: $SIZE_FILE1, Remote: $SIZE_REMOTE1"
        FILE_SIZE_CORRECT_IPS+=("$ip")
    else
        log_message "File size mismatch on $ip. Local: $SIZE_FILE1, Remote: $SIZE_REMOTE1"
        FILE_SIZE_MISMATCH_IPS+=("$ip")
        ((FAIL_COUNT++))
    fi
done

# =========================================
# Install the copied file
# =========================================
log_message "Starting installation on all servers..."
for ip in "${IP_RANGE[@]}"; do
    log_message "Installing on $ip..."
    sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "
        echo '$PASSWORD' | sudo -S dpkg -i /home/nvidia/Documents/$(basename "$FILE1_PATH") && \
        echo '$PASSWORD' | sudo -S apt-get install -f -y
    " > "output_$ip.log" 2>&1 &
done
wait

# =========================================
# Verify installation and service status
# =========================================
SERVICE_NAME="i2v_analytic_server_gpu.service"
for ip in "${IP_RANGE[@]}"; do
    INSTALL_OK=0
    if grep -q "Setting up" "output_$ip.log"; then
        log_message "Package installation detected on $ip"
        INSTALL_OK=1
        INSTALLATION_SUCCESS_IPS+=("$ip")
    else
        log_message "Package installation failed on $ip"
        INSTALL_OK=0
        INSTALLATION_FAILED_IPS+=("$ip")
    fi

    SERVICE_STATUS=$(sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "systemctl is-active $SERVICE_NAME")
    if [[ "$SERVICE_STATUS" == "active" && "$INSTALL_OK" -eq 1 ]]; then
        log_message "Success: $SERVICE_NAME is active on $ip"
        SERVICE_ACTIVE_IPS+=("$ip")
        ((SUCCESS_COUNT++))
    else
        log_message "Failed: $SERVICE_NAME not active on $ip"
        SERVICE_INACTIVE_IPS+=("$ip")
        ((FAIL_COUNT++))
    fi

    rm -f "output_$ip.log"
done

# =========================================
# Check folder creation
# =========================================
log_message "Checking folder creation at /opt/i2v/analytic_server_gpu..."
for ip in "${IP_RANGE[@]}"; do
    log_message "Checking /opt/i2v/analytic_server_gpu folder on $ip..."
    
    # Check if folder exists
    FOLDER_EXISTS=$(sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "
        if [ -d \"/opt/i2v/analytic_server_gpu\" ]; then
            echo 'exists'
        else
            echo 'missing'
        fi
    ")
    
    if [[ "$FOLDER_EXISTS" == "exists" ]]; then
        log_message "Folder /opt/i2v/analytic_server_gpu exists on $ip"
        FOLDER_CREATED_IPS+=("$ip")
    else
        log_message "Folder /opt/i2v/analytic_server_gpu missing on $ip"
        FOLDER_MISSING_IPS+=("$ip")
    fi
done

# =========================================
# Restore user_data and restart service
# =========================================
log_message "Starting restoration of user_data and restarting service..."
for ip in "${IP_RANGE[@]}"; do
    log_message "Processing $ip..."
    RESTORE_RESULT=$(sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "
        if [ -d /home/nvidia/Documents/user_data ]; then
            echo '$PASSWORD' | sudo -S cp -r /home/nvidia/Documents/user_data /opt/i2v/analytic_server_gpu/ 2>&1 && \
            echo '$PASSWORD' | sudo -S systemctl restart i2v_analytic_server_gpu.service 2>&1 && \
            echo 'RESTORE_SUCCESS' || echo 'RESTORE_FAILED'
        else
            echo 'RESTORE_SKIPPED: No user_data found on $ip'
        fi
    " 2>&1)
    
    if echo "$RESTORE_RESULT" | grep -q "RESTORE_SUCCESS"; then
        log_message "Restore and restart successful on $ip"
        RESTORE_SUCCESS_IPS+=("$ip")
    elif echo "$RESTORE_RESULT" | grep -q "RESTORE_FAILED"; then
        log_message "Restore and restart failed on $ip"
        RESTORE_FAILED_IPS+=("$ip")
    else
        log_message "No user_data to restore on $ip"
    fi
done
log_message "Restoration and restart completed."

# =========================================
# Final verification after restart
# =========================================
log_message "Final service status check after restart..."
declare -a FINAL_SERVICE_ACTIVE_IPS
declare -a FINAL_SERVICE_INACTIVE_IPS

for ip in "${IP_RANGE[@]}"; do
    FINAL_STATUS=$(sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "systemctl is-active i2v_analytic_server_gpu.service")
    if [[ "$FINAL_STATUS" == "active" ]]; then
        log_message "Final check: Service ACTIVE on $ip"
        FINAL_SERVICE_ACTIVE_IPS+=("$ip")
    else
        log_message "Final check: Service INACTIVE on $ip"
        FINAL_SERVICE_INACTIVE_IPS+=("$ip")
    fi
done


# =========================================
# Face Manager verification and installation (Post Deployment)
# =========================================
log_message "Starting Face Manager verification on all servers..."

declare -a FACEMANAGER_FOLDER_EXISTS_IPS
declare -a FACEMANAGER_FOLDER_MISSING_IPS
declare -a FACEMANAGER_INSTALL_SUCCESS_IPS
declare -a FACEMANAGER_INSTALL_FAILED_IPS
declare -a FACEMANAGER_SERVICE_ACTIVE_IPS
declare -a FACEMANAGER_SERVICE_INACTIVE_IPS

for ip in "${IP_RANGE[@]}"; do
    log_message "Checking Face Manager folder on $ip..."
    
    FOLDER_CHECK=$(sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "
        if [ -d /opt/i2v/face_manager ]; then
            echo 'EXISTS'
        else
            echo 'MISSING'
        fi
    ")

    if [[ "$FOLDER_CHECK" == "EXISTS" ]]; then
        log_message "Face Manager folder already exists on $ip"
        FACEMANAGER_FOLDER_EXISTS_IPS+=("$ip")
        continue
    else
        log_message "Face Manager folder missing on $ip — attempting installation..."
        FACEMANAGER_FOLDER_MISSING_IPS+=("$ip")

        INSTALL_RESULT=$(sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "
            if [ -f /home/nvidia/Documents/i2v_face_manager_oct_2025.deb ]; then
                echo '$PASSWORD' | sudo -S dpkg -i /home/nvidia/Documents/i2v_face_manager_oct_2025.deb 2>&1
                echo '$PASSWORD' | sudo -S apt-get install -f -y 2>&1
            else
                echo 'MISSING_DEB'
            fi
        " 2>&1)

        if echo "$INSTALL_RESULT" | grep -q "MISSING_DEB"; then
            log_message "Face Manager deb package missing on $ip — skipping installation."
            FACEMANAGER_INSTALL_FAILED_IPS+=("$ip")
            continue
        elif echo "$INSTALL_RESULT" | grep -qi "Setting up"; then
            log_message "Face Manager installation completed on $ip. Waiting briefly before verification..."
            sleep 10  # give some time for service to initialize
            FACEMANAGER_INSTALL_SUCCESS_IPS+=("$ip")
        else
            log_message "Face Manager installation failed on $ip"
            FACEMANAGER_INSTALL_FAILED_IPS+=("$ip")
            continue
        fi

        # Verify folder and service
        VERIFY_RESULT=$(sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "
            FOLDER_OK='no'
            SERVICE_OK='no'
            if [ -d /opt/i2v/face_manager ]; then
                FOLDER_OK='yes'
            fi
            if systemctl is-active --quiet i2vfacemanager.service; then
                SERVICE_OK='yes'
            fi
            echo \"\$FOLDER_OK|\$SERVICE_OK\"
        ")

        FOLDER_OK=$(echo "$VERIFY_RESULT" | cut -d'|' -f1)
        SERVICE_OK=$(echo "$VERIFY_RESULT" | cut -d'|' -f2)

        if [[ "$FOLDER_OK" == "yes" ]]; then
            log_message "Face Manager folder created successfully on $ip"
        else
            log_message "Face Manager folder still missing on $ip after installation"
        fi

        if [[ "$SERVICE_OK" == "yes" ]]; then
            log_message "Face Manager service is active on $ip"
            FACEMANAGER_SERVICE_ACTIVE_IPS+=("$ip")
        else
            log_message "Face Manager service is inactive on $ip"
            FACEMANAGER_SERVICE_INACTIVE_IPS+=("$ip")
        fi
    fi
done

log_message "Face Manager verification completed on all servers."

# =========================================
# Face Manager Summary
# =========================================
log_message "========================================"
log_message "FACE MANAGER STATUS SUMMARY"
log_message "========================================"
log_message "Folder already existed on: ${#FACEMANAGER_FOLDER_EXISTS_IPS[@]} servers - ${FACEMANAGER_FOLDER_EXISTS_IPS[*]}"
log_message "Folder missing initially: ${#FACEMANAGER_FOLDER_MISSING_IPS[@]} servers - ${FACEMANAGER_FOLDER_MISSING_IPS[*]}"
log_message ""
log_message "Installation success: ${#FACEMANAGER_INSTALL_SUCCESS_IPS[@]} servers - ${FACEMANAGER_INSTALL_SUCCESS_IPS[*]}"
log_message "Installation failed: ${#FACEMANAGER_INSTALL_FAILED_IPS[@]} servers - ${FACEMANAGER_INSTALL_FAILED_IPS[*]}"
log_message ""
log_message "Service active: ${#FACEMANAGER_SERVICE_ACTIVE_IPS[@]} servers - ${FACEMANAGER_SERVICE_ACTIVE_IPS[*]}"
log_message "Service inactive: ${#FACEMANAGER_SERVICE_INACTIVE_IPS[@]} servers - ${FACEMANAGER_SERVICE_INACTIVE_IPS[*]}"
log_message ""
log_message "Face Manager verification completed successfully."


# =========================================
# Detailed Summary
# =========================================
log_message "========================================"
log_message "DETAILED DEPLOYMENT SUMMARY"
log_message "========================================"
log_message "Total Servers: ${#IP_RANGE[@]}"
log_message "Successful Installs: $SUCCESS_COUNT"
log_message "Failed Installs: $FAIL_COUNT"
log_message ""

log_message "BACKUP STATUS:"
log_message "Backup success: ${#BACKUP_SUCCESS_IPS[@]} servers - ${BACKUP_SUCCESS_IPS[*]}"
log_message "Backup failed: ${#BACKUP_FAILED_IPS[@]} servers - ${BACKUP_FAILED_IPS[*]}"
log_message ""

log_message "UNINSTALLATION STATUS:"
log_message "Uninstall success: ${#UNINSTALL_SUCCESS_IPS[@]} servers - ${UNINSTALL_SUCCESS_IPS[*]}"
log_message "Uninstall failed: ${#UNINSTALL_FAILED_IPS[@]} servers - ${UNINSTALL_FAILED_IPS[*]}"
log_message ""

log_message "CLEANUP STATUS:"
log_message "Cleanup success: ${#CLEANUP_SUCCESS_IPS[@]} servers - ${CLEANUP_SUCCESS_IPS[*]}"
log_message "Cleanup failed: ${#CLEANUP_FAILED_IPS[@]} servers - ${CLEANUP_FAILED_IPS[*]}"
log_message ""

log_message "FILE SIZE VERIFICATION:"
log_message "Correct file size: ${#FILE_SIZE_CORRECT_IPS[@]} servers - ${FILE_SIZE_CORRECT_IPS[*]}"
log_message "File size mismatch: ${#FILE_SIZE_MISMATCH_IPS[@]} servers - ${FILE_SIZE_MISMATCH_IPS[*]}"
log_message ""

log_message "INSTALLATION STATUS:"
log_message "Installation success: ${#INSTALLATION_SUCCESS_IPS[@]} servers - ${INSTALLATION_SUCCESS_IPS[*]}"
log_message "Installation failed: ${#INSTALLATION_FAILED_IPS[@]} servers - ${INSTALLATION_FAILED_IPS[*]}"
log_message ""

log_message "SERVICE STATUS (Initial):"
log_message "Service active: ${#SERVICE_ACTIVE_IPS[@]} servers - ${SERVICE_ACTIVE_IPS[*]}"
log_message "Service inactive: ${#SERVICE_INACTIVE_IPS[@]} servers - ${SERVICE_INACTIVE_IPS[*]}"
log_message ""

log_message "FOLDER CREATION STATUS:"
log_message "Folder created: ${#FOLDER_CREATED_IPS[@]} servers - ${FOLDER_CREATED_IPS[*]}"
log_message "Folder missing: ${#FOLDER_MISSING_IPS[@]} servers - ${FOLDER_MISSING_IPS[*]}"
log_message ""

log_message "RESTORE STATUS:"
log_message "Restore success: ${#RESTORE_SUCCESS_IPS[@]} servers - ${RESTORE_SUCCESS_IPS[*]}"
log_message "Restore failed: ${#RESTORE_FAILED_IPS[@]} servers - ${RESTORE_FAILED_IPS[*]}"
log_message ""

log_message "FINAL SERVICE STATUS (After Restart):"
log_message "Service active: ${#FINAL_SERVICE_ACTIVE_IPS[@]} servers - ${FINAL_SERVICE_ACTIVE_IPS[*]}"
log_message "Service inactive: ${#FINAL_SERVICE_INACTIVE_IPS[@]} servers - ${FINAL_SERVICE_INACTIVE_IPS[*]}"
log_message ""

log_message "OVERALL SUCCESS RATE: $((SUCCESS_COUNT * 100 / ${#IP_RANGE[@]}))%"
log_message "Check $LOG_FILE for full details."	
