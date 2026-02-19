#!/bin/bash

# =========================================
# Define variables
# =========================================
FILE1_PATH="/home/trisim-frs/Pictures/i2v_face_manager_oct_2025.deb"
IP_RANGE=("10.73.2.50"

)
 # Target IPs
USER="nvidia"
PASSWORD="nvidia"
LOG_FILE="script_log2.txt"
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
declare -a SIZE_MISMATCH_DEB_IPS
declare -a SUCCESS_MAKING_FOLDERS_IPS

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
EXPECTED_SIZE=775000000  # 775MB in bytes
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
# Cleanup old packages
# =========================================
log_message "Starting cleanup of old .deb packages from Documents..."
for ip in "${IP_RANGE[@]}"; do
    log_message "Processing $ip..."
    sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "
        rm -f /home/nvidia/Documents/i2v_face_*.deb
        echo 'Old deb packages removed from Documents on $ip'
    " >> "$LOG_FILE" 2>&1 &
done
wait
log_message "Cleanup of old packages completed on all servers."

# =========================================
# File transfer (only FILE1)
# =========================================
log_message "Starting file transfer of $(basename "$FILE1_PATH")..."
for ip in "${IP_RANGE[@]}"; do
    if [[ $(check_file_exist "$ip") == "File already exists." ]]; then
        log_message "File already exists on $ip. Skipping transfer."
    else
        log_message "Transferring ${FILE1_PATH} to ${ip}:/home/nvidia/Documents/"
        sshpass -p "$PASSWORD" scp -o 'StrictHostKeyChecking=no' "$FILE1_PATH" "$USER@$ip":/home/nvidia/Documents/ >> "$LOG_FILE" 2>&1 &
    fi
done
wait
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
SERVICE_NAME="i2vfacemanager.service"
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
# Check folder creation and deb package size
# =========================================
log_message "Checking folder creation and deb package integrity..."
for ip in "${IP_RANGE[@]}"; do
    log_message "Checking /opt/i2v/ folder and deb package on $ip..."
    
    # Check if folder exists
    FOLDER_EXISTS=$(sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "
        if [ -d \"/opt/i2v/face_manager\" ]; then
            echo 'exists'
        else
            echo 'missing'
        fi
    ")
    
    # Check deb package size and existence
    DEB_INFO=$(sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "
        DEB_PATH=\"/home/nvidia/Documents/$(basename "$FILE1_PATH")\"
        if [ -f \"\$DEB_PATH\" ]; then
            SIZE=\$(stat -c%s \"\$DEB_PATH\")
            echo \"present:\$SIZE\"
        else
            echo \"missing:0\"
        fi
    ")
    
    DEB_STATUS=$(echo "$DEB_INFO" | cut -d':' -f1)
    DEB_SIZE=$(echo "$DEB_INFO" | cut -d':' -f2)
    
    if [[ "$FOLDER_EXISTS" == "exists" ]]; then
        log_message "Folder /opt/i2v/face_manager exists on $ip"
        FOLDER_CREATED_IPS+=("$ip")
    else
        log_message "Folder /opt/i2v/face_manager missing on $ip"
        FOLDER_MISSING_IPS+=("$ip")
        
        # Check deb package for folder creation attempt
        if [[ "$DEB_STATUS" == "present" && "$DEB_SIZE" -ge "$EXPECTED_SIZE" ]]; then
            log_message "Deb package exists with correct size ($DEB_SIZE bytes) on $ip, attempting to create folder..."
            
            # Try to install the deb package to create folder
            INSTALL_RESULT=$(sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "
                echo '$PASSWORD' | sudo -S dpkg -i /home/nvidia/Documents/$(basename "$FILE1_PATH") 2>&1 && \
                echo 'success' || echo 'failed'
            ")
            
            # Check if folder was created after installation attempt
            FOLDER_AFTER_INSTALL=$(sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "
                if [ -d \"/opt/i2v/face_manager\" ]; then
                    echo 'exists'
                else
                    echo 'missing'
                fi
            ")
            
            if [[ "$FOLDER_AFTER_INSTALL" == "exists" ]]; then
                log_message "Successfully created folder on $ip after manual installation"
                SUCCESS_MAKING_FOLDERS_IPS+=("$ip")
                FOLDER_CREATED_IPS+=("$ip")
                # Remove from missing array if now present
                FOLDER_MISSING_IPS=("${FOLDER_MISSING_IPS[@]/$ip}")
            else
                log_message "Failed to create folder on $ip even after manual installation"
                SIZE_MISMATCH_DEB_IPS+=("$ip")
            fi
        else
            log_message "Deb package missing or size mismatch on $ip (Size: $DEB_SIZE, Expected: $EXPECTED_SIZE)"
            SIZE_MISMATCH_DEB_IPS+=("$ip")
        fi
    fi
done

# =========================================
# Restart service
# =========================================
log_message "Starting service restart on all servers..."
for ip in "${IP_RANGE[@]}"; do
    log_message "Processing $ip..."
    sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "
        echo '$PASSWORD' | sudo -S systemctl restart i2vfacemanager.service
        STATUS=\$(systemctl is-active i2vfacemanager.service)
        if [ \"\$STATUS\" = \"active\" ]; then
            echo 'Service restarted successfully on $ip'
        else
            echo 'Service failed to restart on $ip'
        fi
    " >> "$LOG_FILE" 2>&1 &
done
wait
log_message "Service restart completed on all servers."

# =========================================
# Final verification after restart
# =========================================
log_message "Final service status check after restart..."
declare -a FINAL_SERVICE_ACTIVE_IPS
declare -a FINAL_SERVICE_INACTIVE_IPS

for ip in "${IP_RANGE[@]}"; do
    FINAL_STATUS=$(sshpass -p "$PASSWORD" ssh -o 'StrictHostKeyChecking=no' "$USER@$ip" "systemctl is-active i2vfacemanager.service")
    if [[ "$FINAL_STATUS" == "active" ]]; then
        log_message "Final check: Service ACTIVE on $ip"
        FINAL_SERVICE_ACTIVE_IPS+=("$ip")
    else
        log_message "Final check: Service INACTIVE on $ip"
        FINAL_SERVICE_INACTIVE_IPS+=("$ip")
    fi
done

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

log_message "DEB PACKAGE INTEGRITY:"
log_message "Deb size mismatch/missing: ${#SIZE_MISMATCH_DEB_IPS[@]} servers - ${SIZE_MISMATCH_DEB_IPS[*]}"
log_message "Folders created after manual install: ${#SUCCESS_MAKING_FOLDERS_IPS[@]} servers - ${SUCCESS_MAKING_FOLDERS_IPS[*]}"
log_message ""

log_message "FINAL SERVICE STATUS (After Restart):"
log_message "Service active: ${#FINAL_SERVICE_ACTIVE_IPS[@]} servers - ${FINAL_SERVICE_ACTIVE_IPS[*]}"
log_message "Service inactive: ${#FINAL_SERVICE_INACTIVE_IPS[@]} servers - ${FINAL_SERVICE_INACTIVE_IPS[*]}"
log_message ""

log_message "OVERALL SUCCESS RATE: $((SUCCESS_COUNT * 100 / ${#IP_RANGE[@]}))%"
log_message "Check $LOG_FILE for full details."
