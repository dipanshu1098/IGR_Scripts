#!/bin/bash

# Define variables
DEB_FILE_PATH="/home/nvidia/Documents/rabbitmqDependency/rabbitmq/rabbitmq-server.deb"
ERLANG_DEB_DIR="/home/nvidia/Documents/rabbitmqDependency/erlang"
IP_RANGE=("10.14.25.50" "10.73.17.82" "10.2.9.82" "10.13.17.50" "10.2.73.82" 
)
USER="nvidia"
PASSWORD="nvidia"
LOG_FILE="step1.txt"
RABBITMQ_PORT=5672

# Function to log messages with timestamps
log_message() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

# Function to install local Erlang packages
install_erlang() {
    local ip=$1
    
    log_message "Transferring Erlang packages to $ip"
    
    # Transfer all Erlang packages
    if ! sshpass -p "$PASSWORD" scp -o StrictHostKeyChecking=no $ERLANG_DEB_DIR/*.deb "$USER@$ip:/tmp/" >> "$LOG_FILE" 2>&1; then
        log_message "Error: Failed to transfer Erlang packages to $ip"
        return 1
    fi
    
    log_message "Installing Erlang packages on $ip"
    
    # Install all packages
    if sshpass -p "$PASSWORD" ssh -o StrictHostKeyChecking=no "$USER@$ip" \
       "echo '$PASSWORD' | sudo -S dpkg -i /tmp/erlang-*.deb || \
        echo '$PASSWORD' | sudo -S apt-get install -f -y"; then
        log_message "Erlang installed successfully on $ip"
        return 0
    else
        log_message "Error: Failed to install Erlang packages on $ip"
        return 1
    fi
}

# More accurate port check function
check_port_occupied() {
    local ip=$1
    local port_status
    
    port_status=$(sshpass -p "$PASSWORD" ssh -o StrictHostKeyChecking=no "$USER@$ip" \
        "echo '$PASSWORD' | sudo -S lsof -i :$RABBITMQ_PORT -sTCP:LISTEN 2>/dev/null | wc -l")
    
    if [[ "$port_status" -gt 0 ]]; then
        echo "occupied"
    else
        echo "free"
    fi
}

# Enhanced RabbitMQ service check
check_rabbitmq_service() {
    local ip=$1
    if sshpass -p "$PASSWORD" ssh -o StrictHostKeyChecking=no "$USER@$ip" \
       "echo '$PASSWORD' | sudo -S systemctl list-unit-files | grep -q rabbitmq-server || \
        echo '$PASSWORD' | sudo -S [ -f /etc/rabbitmq/rabbitmq-env.conf ] || \
        dpkg -l | grep -q rabbitmq-server"; then
        echo "exists"
    else
        echo "not_exists"
    fi
}

# Main deployment process
log_message "Starting deployment on ${#IP_RANGE[@]} devices"
ALREADY_RUNNING=0
SUCCESS_INSTALL=0
FAILED_INSTALL=0

for ip in "${IP_RANGE[@]}"; do
    log_message "Processing $ip..."
    
    # First check if port 5672 is occupied
    port_status=$(check_port_occupied "$ip")
    service_status=$(check_rabbitmq_service "$ip")

    if [[ "$port_status" == "occupied" && "$service_status" == "exists" ]]; then
        log_message "RabbitMQ service exists and port is occupied on $ip (skipping)"
        ((ALREADY_RUNNING++))
        continue
    fi

    # Install Erlang first
    if ! install_erlang "$ip"; then
        log_message "Error: Failed to install Erlang dependencies on $ip"
        ((FAILED_INSTALL++))
        continue
    fi

    # Transfer RabbitMQ package
    if ! sshpass -p "$PASSWORD" scp -o StrictHostKeyChecking=no "$DEB_FILE_PATH" "$USER@$ip:/tmp/" >> "$LOG_FILE" 2>&1; then
        log_message "Error: Failed to transfer RabbitMQ package to $ip"
        ((FAILED_INSTALL++))
        continue
    fi

    # Install RabbitMQ
    if sshpass -p "$PASSWORD" ssh -o StrictHostKeyChecking=no "$USER@$ip" \
       "echo '$PASSWORD' | sudo -S dpkg -i /tmp/$(basename "$DEB_FILE_PATH") && \
        echo '$PASSWORD' | sudo -S apt-get install -f -y && \
        echo '$PASSWORD' | sudo -S systemctl enable rabbitmq-server && \
        echo '$PASSWORD' | sudo -S systemctl start rabbitmq-server"; then
        log_message "Success: RabbitMQ installed on $ip"
        ((SUCCESS_INSTALL++))
    else
        log_message "Error: RabbitMQ installation failed on $ip"
        ((FAILED_INSTALL++))
    fi
done

# Clean up remote packages
for ip in "${IP_RANGE[@]}"; do
    sshpass -p "$PASSWORD" ssh -o StrictHostKeyChecking=no "$USER@$ip" \
       "echo '$PASSWORD' | sudo -S rm -f /tmp/erlang-*.deb /tmp/$(basename "$DEB_FILE_PATH")" >> "$LOG_FILE" 2>&1
done

# Deployment summary
log_message "=== Deployment Summary ==="
log_message "Total devices processed: ${#IP_RANGE[@]}"
log_message "RabbitMQ exists and port occupied (skipped): $ALREADY_RUNNING"
log_message "Successfully installed: $SUCCESS_INSTALL"
log_message "Failed installations: $FAILED_INSTALL"
log_message "Detailed logs available in $LOG_FILE"

exit 0