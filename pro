#!/bin/bash

# Path to store proxy user credentials for easier management
USER_LIST_FILE="/etc/danted_users.list"

# Standard ANSI Color Codes for terminal
RED='\e[1;31m'
GREEN='\e[1;32m'
YELLOW='\e[1;33m'
BLUE='\e[1;34m'
CYAN='\e[1;36m'
NC='\e[0m' # No Color (Reset)

# Check if run as root
if [ "$EUID" -ne 0 ]; then
  echo -e "${RED}Error: This script must be run as root.${NC}"
  exit 1
fi

# Detect Operating System
OS=""
if [ -f /etc/os-release ]; then
    . /etc/os-release
    OS=$ID
fi

# Dynamically set config path and service name based on OS
CONF_FILE="/etc/danted.conf"
SERVICE_NAME="danted"

if [[ "$OS" != "ubuntu" && "$OS" != "debian" ]]; then
    CONF_FILE="/etc/sockd.conf"
    SERVICE_NAME="sockd"
fi

# Detect nologin shell for proxy users (high security, prevents SSH login)
NOLOGIN_SHELL="/bin/false"
if [ -f /usr/sbin/nologin ]; then
    NOLOGIN_SHELL="/usr/sbin/nologin"
elif [ -f /sbin/nologin ]; then
    NOLOGIN_SHELL="/sbin/nologin"
fi

# Verify if Dante proxy is already installed
is_installed() {
    if [ -f "$CONF_FILE" ] && (command -v danted >/dev/null || command -v sockd >/dev/null); then
        return 0 # Installed
    else
        return 1 # Not installed
    fi
}

# Extract current port from active config
get_current_port() {
    if [ -f "$CONF_FILE" ]; then
        # Safely extract only the port number by targeting the 'port = [number]' syntax
        local port=$(grep -i "port" "$CONF_FILE" | grep -oE 'port[[:space:]]*=[[:space:]]*[0-9]+' | head -n 1 | grep -oE '[0-9]+')
        if [ -n "$port" ]; then
            echo "$port"
            return
        fi
    fi
    echo "1080" # Default port if config is missing
}

# Install and configure Dante SOCKS5 proxy
install_dante() {
    echo -e "${YELLOW}Checking and installing system dependencies...${NC}"
    
    if [[ "$OS" == "ubuntu" || "$OS" == "debian" ]]; then
        apt-get update -y
        apt-get install dante-server ufw curl iproute2 -y
    elif [[ "$OS" == "centos" || "$OS" == "rhel" || "$OS" == "rocky" || "$OS" == "almalinux" || "$OS" == "fedora" ]]; then
        yum install epel-release -y
        yum install dante-server firewalld curl iproute -y
    else
        echo -e "${RED}Error: Unsupported operating system.${NC}"
        exit 1
    fi

    # Ask for custom port or auto-assign
    read -p "Enter a custom port [Press Enter to auto-assign from 1080]: " CUSTOM_PORT < /dev/tty
    if [ -z "$CUSTOM_PORT" ]; then
        PORT=1080
        while ss -tuln | grep -qE "(:$PORT\b)"; do
            PORT=$((PORT + 1))
        done
        echo -e "${GREEN}Auto-assigned available port: $PORT${NC}"
    else
        if [[ "$CUSTOM_PORT" =~ ^[0-9]+$ ]] && [ "$CUSTOM_PORT" -ge 1 ] && [ "$CUSTOM_PORT" -le 65535 ]; then
            PORT=$CUSTOM_PORT
            echo -e "${GREEN}Using custom port: $PORT${NC}"
        else
            echo -e "${RED}Invalid port! Auto-assigning instead...${NC}"
            PORT=1080
            while ss -tuln | grep -qE "(:$PORT\b)"; do
                PORT=$((PORT + 1))
            done
            echo -e "${GREEN}Auto-assigned available port: $PORT${NC}"
        fi
    fi

    INTERFACE=$(ip route show default | awk '/default/ {print $5}')

    # Generate optimized configuration file
    cat <<EOF > "$CONF_FILE"
logoutput: syslog
user.privileged: root
user.unprivileged: nobody
internal: 0.0.0.0 port = $PORT
internal: :: port = $PORT
external: $INTERFACE
clientmethod: none
socksmethod: username
client pass {
    from: 0.0.0.0/0 to: 0.0.0.0/0
    log: error
}
client pass {
    from: ::/0 to: ::/0
    log: error
}
socks pass {
    from: 0.0.0.0/0 to: 0.0.0.0/0
    log: error
}
socks pass {
    from: ::/0 to: ::/0
    log: error
}
socks pass {
    from: 0.0.0.0/0 to: ::/0
    log: error
}
socks pass {
    from: ::/0 to: 0.0.0.0/0
    log: error
}
EOF

    # Firewall configuration
    if command -v ufw >/dev/null 2>&1; then
        ufw allow $PORT/tcp
    elif command -v firewall-cmd >/dev/null 2>&1; then
        firewall-cmd --add-port=$PORT/tcp --permanent
        firewall-cmd --reload
    fi

    # Start and enable the service
    systemctl restart "$SERVICE_NAME"
    systemctl enable "$SERVICE_NAME"

    # Create safe credentials file if it does not exist
    touch "$USER_LIST_FILE"
    chmod 600 "$USER_LIST_FILE"
    
    echo -e "${GREEN}Dante SOCKS5 Proxy installed & configured successfully on port $PORT!${NC}"
    sleep 2
}

# Fetch server IPv4 and IPv6 addresses with failover and timeouts
get_ips() {
    SERVER_IP=$(curl -s -4 --connect-timeout 5 https://api.ipify.org || curl -s -4 --connect-timeout 5 https://ifconfig.me || echo "127.0.0.1")
    SERVER_IPV6=$(curl -s -6 --connect-timeout 5 https://api64.ipify.org || curl -s -6 --connect-timeout 5 https://icanhazip.com || echo "")
}

# Create a new SOCKS5 user
add_proxy_user() {
    clear
    echo -e "${CYAN}=========================${NC}"
    echo -e "${GREEN}     CREATE NEW USER     ${NC}"
    echo -e "${CYAN}=========================${NC}"
    echo "1) Generate Random Username & Password"
    echo "2) Define Custom Username & Password"
    echo -e "${CYAN}-------------------------${NC}"
    
    local mode=""
    read -p "Select an option [1-2]: " mode < /dev/tty

    local username=""
    local password=""

    if [ "$mode" == "1" ]; then
        username=$(LC_ALL=C tr -dc 'a-z' </dev/urandom | head -c 8)
        password=$(LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 12)
        echo -e "${GREEN}Random Username: $username${NC}"
        echo -e "${GREEN}Random Password: $password${NC}"
    elif [ "$mode" == "2" ]; then
        while true; do
            read -p "Enter custom username (alphanumeric only): " username < /dev/tty
            if [[ ! "$username" =~ ^[a-zA-Z0-9_]+$ ]]; then
                echo -e "${RED}Error: Invalid username! Use letters, numbers, and underscores only.${NC}"
                continue
            fi
            if id "$username" &>/dev/null; then
                echo -e "${RED}Error: Username already exists on the system! Try another one.${NC}"
                continue
            fi
            break
        done
        read -p "Enter custom password: " password < /dev/tty
    else
        echo -e "${RED}Invalid option. Returning to main menu...${NC}"
        sleep 2
        return
    fi

    # Create system user without interactive shell access for security
    useradd --shell "$NOLOGIN_SHELL" -M "$username"
    echo "$username:$password" | chpasswd

    # Save details to database file
    echo "$username:$password" >> "$USER_LIST_FILE"

    get_ips
    local port=$(get_current_port)

    echo ""
    echo -e "${GREEN}================================================"
    echo "User created successfully! Connection details:"
    echo "$username:$password@$SERVER_IP:$port"
    if [ -n "$SERVER_IPV6" ]; then
        echo "$username:$password@[$SERVER_IPV6]:$port"
    fi
    echo -e "================================================"
    echo -e "${NC}"
    read -p "Press Enter to return to main menu..." < /dev/tty
}

# Display all configured proxy users
list_proxy_users() {
    clear
    echo -e "${CYAN}=========================${NC}"
    echo -e "${GREEN}    PROXY USERS LIST     ${NC}"
    echo -e "${CYAN}=========================${NC}"
    
    if [ ! -s "$USER_LIST_FILE" ]; then
        echo -e "${YELLOW}No users found or the user list is empty.${NC}"
        echo ""
        read -p "Press Enter to return to main menu..." < /dev/tty
        return
    fi

    get_ips
    local port=$(get_current_port)
    local count=1

    echo -e "${YELLOW}Standard SOCKS5 format for copy-pasting:${NC}"
    echo "------------------------------------------------"
    while IFS=: read -r user pass; do
        if [ -n "$user" ] && [ -n "$pass" ]; then
            echo -e "${GREEN}$count)${NC} $user:$pass@$SERVER_IP:$port"
            count=$((count + 1))
        fi
    done < "$USER_LIST_FILE"
    echo "------------------------------------------------"
    echo ""
    read -p "Press Enter to return to main menu..." < /dev/tty
}

# Safely delete an existing user
delete_proxy_user() {
    clear
    echo -e "${CYAN}=========================${NC}"
    echo -e "${RED}    DELETE PROXY USER    ${NC}"
    echo -e "${CYAN}=========================${NC}"
    
    if [ ! -s "$USER_LIST_FILE" ]; then
        echo -e "${YELLOW}No users available to delete.${NC}"
        echo ""
        read -p "Press Enter to return to main menu..." < /dev/tty
        return
    fi

    local count=1
    local temp_users=()
    
    echo -e "${YELLOW}Active SOCKS5 Users on Server:${NC}"
    echo "---------------------------"
    while IFS=: read -r user pass; do
        if [ -n "$user" ]; then
            echo -e "${GREEN}$count)${NC} $user"
            temp_users[$count]="$user"
            count=$((count + 1))
        fi
    done < "$USER_LIST_FILE"
    echo "---------------------------"
    
    local selection=""
    read -p "Enter user index number to delete (or 'q' to cancel): " selection < /dev/tty
    
    if [ "$selection" == "q" ] || [ -z "$selection" ]; then
        echo -e "${YELLOW}Operation cancelled.${NC}"
        sleep 1.5
        return
    fi

    local target_user="${temp_users[$selection]}"

    if [ -n "$target_user" ]; then
        # Physically remove user from Linux environment
        userdel "$target_user"
        
        # Remove user from credentials manager file
        sed -i "/^$target_user:/d" "$USER_LIST_FILE"
        
        echo -e "${GREEN}User '$target_user' successfully deleted from server and database.${NC}"
    else
        echo -e "${RED}Error: Invalid index selected!${NC}"
    fi
    sleep 2
}

# Completely uninstall Dante and remove all proxy users
uninstall_dante() {
    clear
    echo -e "${CYAN}====================================${NC}"
    echo -e "${RED}     COMPLETELY UNINSTALL DANTE     ${NC}"
    echo -e "${CYAN}====================================${NC}"
    local confirm=""
    read -p "Are you sure you want to remove Dante proxy and ALL created users? (y/n): " confirm < /dev/tty
    if [[ "$confirm" == "y" || "$confirm" == "Y" ]]; then
        echo -e "${YELLOW}Stopping and disabling service...${NC}"
        systemctl stop "$SERVICE_NAME" 2>/dev/null
        systemctl disable "$SERVICE_NAME" 2>/dev/null
        
        echo -e "${YELLOW}Removing packages...${NC}"
        if [[ "$OS" == "ubuntu" || "$OS" == "debian" ]]; then
            apt-get remove --purge dante-server -y
        elif [[ "$OS" == "centos" || "$OS" == "rhel" || "$OS" == "rocky" || "$OS" == "almalinux" || "$OS" == "fedora" ]]; then
            yum remove dante-server -y
        fi
        
        echo -e "${YELLOW}Removing configuration and user list...${NC}"
        rm -f "$CONF_FILE"
        
        # Delete system users created for proxy to clean up the server
        if [ -f "$USER_LIST_FILE" ]; then
            while IFS=: read -r user pass; do
                if [ -n "$user" ]; then
                    userdel "$user" 2>/dev/null
                fi
            done < "$USER_LIST_FILE"
            rm -f "$USER_LIST_FILE"
        fi
        
        echo -e "${GREEN}Dante Proxy has been completely removed from the system!${NC}"
        sleep 2
        exit 0
    else
        echo -e "${YELLOW}Uninstallation cancelled.${NC}"
        sleep 1.5
    fi
}

# Initial Startup Setup & Validation Checks
if is_installed; then
    echo -e "${GREEN}Dante Proxy is already installed and active. Entering management menu...${NC}"
    sleep 1
else
    echo -e "${YELLOW}Dante SOCKS5 Proxy not found or unconfigured. Starting setup...${NC}"
    install_dante
fi

# Main Interface Loop
while true; do
    clear
    echo -e "${CYAN}====================================${NC}"
    echo -e "${GREEN}      Dante SOCKS5 Proxy Manager    ${NC}"
    echo -e "${CYAN}====================================${NC}"
    echo -e "1) ${BLUE}Create New User${NC} (Random or Custom)"
    echo -e "2) ${BLUE}Show All Users List${NC}"
    echo -e "3) ${BLUE}Delete a Specific User${NC}"
    echo -e "4) ${YELLOW}Reinstall / Change Port${NC}"
    echo -e "5) ${RED}Completely Uninstall Dante${NC}"
    echo -e "6) ${RED}Exit${NC}"
    echo -e "${CYAN}====================================${NC}"
    
    main_choice=""
    if ! read -p "Please select an option [1-6]: " main_choice < /dev/tty; then
        echo -e "${RED}Error: Input error occurred. Exiting...${NC}"
        exit 1
    fi

    case $main_choice in
        1)
            add_proxy_user
            ;;
        2)
            list_proxy_users
            ;;
        3)
            delete_proxy_user
            ;;
        4)
            confirm=""
            read -p "Are you sure you want to reinstall and reconfigure proxy? (y/n): " confirm < /dev/tty
            if [[ "$confirm" == "y" || "$confirm" == "Y" ]]; then
                install_dante
            else
                echo -e "${YELLOW}Reinstallation cancelled.${NC}"
                sleep 1.5
            fi
            ;;
        5)
            uninstall_dante
            ;;
        6)
            echo -e "${GREEN}Exiting SOCKS5 Manager. Have a nice day!${NC}"
            exit 0
            ;;
        *)
            echo -e "${RED}Invalid selection. Please try again...${NC}"
            sleep 2
            ;;
    esac
done
