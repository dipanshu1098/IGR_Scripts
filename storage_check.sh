#!/bin/bash

# ================= CONFIGURATION =================
IP_RANGE=(
    "10.63.49.50"
"10.31.49.50"
"10.58.57.50"
"10.17.2.50"
"10.14.9.61"
"10.20.2.50"
"10.24.2.50"
"10.24.17.50"
"10.24.137.50"
"10.24.121.50"
"10.24.57.50"
"10.31.57.146"
"10.0.2.50"
"10.49.2.50"
"10.34.2.50"
"10.33.2.50"
"10.37.2.50"
"10.55.2.50"
"10.69.2.18"
"10.71.2.50"
"10.24.41.82"
"10.42.2.50"
"10.63.33.60"
"10.0.25.50"
"10.8.25.50"
"10.8.41.50"
"10.8.89.50"
"10.11.9.50"
"10.11.17.50"
"10.11.25.50"
"10.2.105.50"
"10.14.17.50"
"10.44.9.50"
"10.5.33.114"
"10.11.2.50"
"10.14.41.60"
"10.20.17.50"
"10.24.81.50"
"10.20.41.50"
"10.24.65.50"
"10.58.9.50"
"10.37.9.50"
"10.31.25.50"
"10.42.17.50"
"10.42.33.50"
"10.42.73.50"
"10.49.81.50"
"10.42.25.50"
"10.49.145.82"
"10.58.41.82"
"10.58.49.50"
"10.55.17.50"
"10.66.33.50"
"10.66.9.50"
"10.71.33.82"
"10.73.82.18"
"10.73.65.50"
"10.24.169.82"
"10.34.57.50"
"10.34.65.50"
"10.34.81.146"
"10.34.89.82"
"10.34.97.82"
"10.44.2.50"
"10.47.3.178"
"10.69.41.50"
"10.73.73.50"
"10.8.2.50"
"10.24.161.50"
"10.14.57.82"
"10.24.33.114"
"10.42.65.60"
"10.5.81.50"
"10.60.2.50"
"10.24.73.50"
"10.39.97.50"
"10.44.49.50"
"10.63.65.50"
"10.39.33.50"
"10.24.33.82"
"10.63.25.60"
"10.13.2.50"
"10.37.57.50"
"10.49.169.50"
"10.24.9.50"
"10.24.33.210"
"10.31.33.50"
"10.34.73.82"
"10.5.9.50"
"10.11.41.50"
"10.11.41.146"
"10.29.25.114"
"10.24.153.146"
"10.29.2.50"
"10.31.2.50"
"10.5.25.50"
"10.42.3.178"
"10.5.73.50"
"10.100.20.60"
"10.0.33.114"
"10.34.17.50"
"10.56.2.50"
"10.66.2.50"
"10.20.25.50"
"10.71.9.50"
"10.100.26.18"
"10.2.33.50"
"10.37.41.18"
"10.29.57.60"
"10.2.3.210"
"10.31.17.50"
"10.39.2.50"
"10.73.2.50"
"10.8.17.50"
"10.11.33.50"
"10.34.33.146"
"10.2.3.82"
"10.39.65.50"
"10.5.41.50"
"10.8.33.50"
"10.24.89.114"
"10.5.89.50"
"10.14.33.50"
"10.39.17.50"
"10.5.17.50"
"10.47.2.50"
"10.24.113.82"
"10.63.81.60"
"10.42.57.60"
"10.8.57.82"
"10.8.81.50"
"10.22.9.50"
"10.49.9.50"
"10.49.49.50"
"10.63.9.60"
"10.63.73.60"
"10.14.97.50"
"10.63.57.60"
"10.37.3.50"
"10.24.25.50"
"10.49.73.82"
"10.2.25.50"
"10.39.9.50"
"10.63.2.50"
"10.31.9.50"
"10.37.65.60"
"10.44.73.114"
"10.11.49.50"
"10.66.41.50"
"10.39.25.50"
"10.34.41.82"
"10.14.2.19"
"10.14.25.50"
"10.73.17.82"
"10.2.9.82"
"10.13.17.50"
"10.2.73.82"
"10.2.2.50"
"10.8.73.50"
"10.58.17.50"
"10.71.41.50"
"10.56.73.50"
"10.71.25.50"
"10.69.25.50"
"10.69.65.50"
"10.39.49.50"
"10.14.73.50"
"10.49.105.50"
"10.33.33.50"
"10.44.89.50"
"10.24.145.50"
"10.22.2.50"
"10.60.41.50"
"10.73.25.50"
"10.60.25.50"
"10.44.65.50"
"10.49.201.50"
"10.0.49.50"
"10.29.41.50"
"10.0.17.50"
"10.0.41.50"
"10.56.65.50"
"10.34.49.82"
"10.5.2.50"
"10.31.73.50"
"10.71.17.114"
"10.73.113.50"
"10.14.89.82"
"10.37.49.60"
"10.60.33.50"
"10.58.33.82"
"10.14.81.60"
"10.29.3.82"
"10.24.129.50"
"10.29.49.50"
"10.47.3.115"
"10.63.17.50"
"10.58.2.50"

)

USER="nvidia"
PASSWORD="nvidia"
TIMEOUT=5

# ================= RESULT ARRAYS =================
STORAGE_OK=()         # Successfully fetched storage
NO_ROOT_FS=()         # df ran but root filesystem not found
UNREACHABLE_IPS=()    # SSH failed
HIGH_USAGE_IPS=()     # Usage > 80%
CRITICAL_USAGE_IPS=() # Usage > 90%

# ================= FUNCTION ======================
check_storage() {
    local ip=$1
    
    # Get storage info for root filesystem only
    output=$(sshpass -p "$PASSWORD" ssh -n \
        -o ConnectTimeout="$TIMEOUT" \
        -o StrictHostKeyChecking=no \
        "$USER@$ip" \
        "df -h / | tail -1" 2>/dev/null)
    
    if [[ -n "$output" ]]; then
        # Extract usage percentage (remove % sign)
        usage=$(echo "$output" | awk '{print $5}' | sed 's/%//')
        
        # Parse the output
        device=$(echo "$output" | awk '{print $1}')
        size=$(echo "$output" | awk '{print $2}')
        used=$(echo "$output" | awk '{print $3}')
        avail=$(echo "$output" | awk '{print $4}')
        percent=$(echo "$output" | awk '{print $5}')
        
        # Store result with IP
        result="$ip : $device - Size: $size, Used: $used, Avail: $avail, Usage: $percent"
        STORAGE_OK+=("$result")
        
        # Check for high usage
        if [[ "$usage" -ge 90 ]]; then
            CRITICAL_USAGE_IPS+=("$ip - $percent used")
        elif [[ "$usage" -ge 80 ]]; then
            HIGH_USAGE_IPS+=("$ip - $percent used")
        fi
    else
        NO_ROOT_FS+=("$ip")
    fi
}

# ================= MAIN LOOP =====================
echo "Checking storage on ${#IP_RANGE[@]} LPUs..."
echo "=========================================="

for ip in "${IP_RANGE[@]}"; do
    echo -n "Checking $ip... "
    
    if sshpass -p "$PASSWORD" ssh -n \
        -o ConnectTimeout="$TIMEOUT" \
        -o StrictHostKeyChecking=no \
        "$USER@$ip" exit 2>/dev/null; then
        check_storage "$ip"
        echo "OK"
    else
        echo "UNREACHABLE"
        UNREACHABLE_IPS+=("$ip")
    fi
done

echo ""
echo "=========================================="
echo ""

# ================= REPORT ========================
echo "===== LPU Storage Usage Report ====="
echo "Total IPs checked: ${#IP_RANGE[@]}"
echo ""

echo "----- Storage Information (All LPUs) -----"
if [ ${#STORAGE_OK[@]} -eq 0 ]; then
    echo "No storage data collected"
else
    printf '%s\n' "${STORAGE_OK[@]}"
fi
echo ""

echo "----- CRITICAL Usage (>90%) -----"
if [ ${#CRITICAL_USAGE_IPS[@]} -eq 0 ]; then
    echo "None"
else
    printf '%s\n' "${CRITICAL_USAGE_IPS[@]}"
fi
echo ""

echo "----- HIGH Usage (>80%) -----"
if [ ${#HIGH_USAGE_IPS[@]} -eq 0 ]; then
    echo "None"
else
    printf '%s\n' "${HIGH_USAGE_IPS[@]}"
fi
echo ""

echo "----- Root Filesystem Not Found -----"
if [ ${#NO_ROOT_FS[@]} -eq 0 ]; then
    echo "None"
else
    printf '%s\n' "${NO_ROOT_FS[@]}"
fi
echo ""

echo "----- Unreachable IPs -----"
if [ ${#UNREACHABLE_IPS[@]} -eq 0 ]; then
    echo "None"
else
    printf '%s\n' "${UNREACHABLE_IPS[@]}"
fi
echo ""

# ================= SUMMARY =======================
echo "===== SUMMARY ====="
echo "Successfully checked: ${#STORAGE_OK[@]} LPUs"
echo "Critical usage: ${#CRITICAL_USAGE_IPS[@]} LPUs"
echo "High usage: ${#HIGH_USAGE_IPS[@]} LPUs"
echo "No root filesystem: ${#NO_ROOT_FS[@]} LPUs"
echo "Unreachable: ${#UNREACHABLE_IPS[@]} LPUs"