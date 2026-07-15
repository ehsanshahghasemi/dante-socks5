#!/bin/bash

USER_LIST_FILE="/etc/danted_users.list"

RED='\e[1;31m'
GREEN='\e[1;32m'
YELLOW='\e[1;33m'
BLUE='\e[1;34m'
CYAN='\e[1;36m'
NC='\e[0m'

if [ "$EUID" -ne 0 ]; then
echo -e "${RED}Error: This script must be run as root.${NC}"
exit 1
fi

OS=""
if [ -f /etc/os-release ]; then
. /etc/os-release
OS=$ID
fi

CONF_FILE="/etc/danted.conf"
SERVICE_NAME="danted"

if [[ "$OS" != "ubuntu" && "$OS" != "debian" ]]; then
CONF_FILE="/etc/sockd.conf"
SERVICE_NAME="sockd"
fi

NOLOGIN_SHELL="/bin/false"
if [ -f /usr/sbin/nologin ]; then
NOLOGIN_SHELL="/usr/sbin/nologin"
elif [ -f /sbin/nologin ]; then
NOLOGIN_SHELL="/sbin/nologin"
fi

is_installed() {
if [ -f "$CONF_FILE" ] && (command -v danted >/dev/null || command -v sockd >/dev/null); then
return 0
else
return 1
fi
}

get_current_port() {
if [ -f "$CONF_FILE" ]; then
local port=$(grep -i "port" "$CONF_FILE" | grep -oE 'port[[:space:]]=[[:space:]][0-9]+' | head -n 1 | grep -oE '[0-9]+')
if [ -n "$port" ]; then
echo "$port"
return
fi
fi
echo "1080"
}

ask_for_port() {
local default_port=$1
local port_input
read -p "Enter the port for Dante Proxy (default: $default_port): " port_input < /dev/tty

if [ -z "$port_input" ]; then
    echo "$default_port"
elif [[ "$port_input" =~ ^[0-9]+$ ]] && [ "$port_input" -ge 1 ] && [ "$port_input" -le 65535 ]; then
    echo "$port_input"
else
    echo "$default_port"
fi


}

install_dante() {
clear
echo -e "${CYAN}=========================${NC}"
echo -e "${GREEN}    INSTALL DANTE PROXY${NC}"
echo -e "${CYAN}=========================${NC}"

echo -e "${YELLOW}Checking and installing system dependencies...${NC}"
if [[ "$OS" == "ubuntu" \vert{}\vert{} "$OS" == "debian" ]]; then
    apt-get update -y > /dev/null 2>&1
    apt-get install dante-server ufw curl iproute2 -y > /dev/null 2>&1
elif [[ "$OS" == "centos" || "$OS" == "rhel" \vert{}\vert{} "$OS" == "rocky" || "$OS" == "almalinux" \vert{}\vert{} "$OS" == "fedora" ]]; then
    yum install epel-release -y > /dev/null 2>&1
    yum install dante-server firewalld curl iproute -y > /dev/null 2>&1
else
    echo -e "${RED}Error: Unsupported operating system.${NC}"
    exit 1
fi

PORT=$(ask_for_port 1080)
echo -e "${GREEN}Configuring Dante on port: $PORT${NC}"

INTERFACE=$(ip route show default | awk '/default/ {print $5}')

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

if command -v ufw >/dev/null 2>&1; then
    ufw allow $PORT/tcp > /dev/null 2>&1
elif command -v firewall-cmd >/dev/null 2>&1; then
    firewall-cmd --add-port=$PORT/tcp --permanent > /dev/null 2>&1
    firewall-cmd --reload > /dev/null 2>&1
fi

systemctl restart "$SERVICE_NAME"
systemctl enable "$SERVICE_NAME" > /dev/null 2>&1

touch "$USER_LIST_FILE"
chmod 600 "$USER_LIST_FILE"

echo -e "${GREEN}Dante SOCKS5 Proxy installed & configured successfully on port $PORT!${NC}"
sleep 2


}

change_proxy_port() {
clear
echo -e "${CYAN}=========================${NC}"
echo -e "${YELLOW}    CHANGE PROXY PORT${NC}"
echo -e "${CYAN}=========================${NC}"

if ! is_installed; then
    echo -e "${RED}Dante Proxy is not installed. Please install it first.${NC}"
    sleep 2
    return
fi

OLD_PORT=$(get_current_port)
echo -e "Current Port: ${GREEN}$OLD_PORT${NC}"

NEW_PORT=$(ask_for_port "$OLD_PORT")

if [ "$OLD_PORT" == "$NEW_PORT" ]; then
    echo -e "${YELLOW}Port unchanged. Returning to menu...${NC}"
    sleep 1.5
    return
fi

echo -e "${YELLOW}Updating configuration...${NC}"
sed -i -E "s/port\s*=\s*[0-9]+/port = $NEW_PORT/g" "$CONF_FILE"

if command -v ufw >/dev/null 2>&1; then
    ufw delete allow $OLD_PORT/tcp > /dev/null 2>&1
    ufw allow $NEW_PORT/tcp > /dev/null 2>&1
elif command -v firewall-cmd >/dev/null 2>&1; then
    firewall-cmd --remove-port=$OLD_PORT/tcp --permanent > /dev/null 2>&1
    firewall-cmd --add-port=$NEW_PORT/tcp --permanent > /dev/null 2>&1
    firewall-cmd --reload > /dev/null 2>&1
fi

systemctl restart "$SERVICE_NAME"
echo -e "${GREEN}Port successfully changed to $NEW_PORT and service restarted!${NC}"
sleep 2


}

get_ips() {
SERVER_IP=$(curl -s -4 --connect-timeout 5 https://api.ipify.org || curl -s -4 --connect-timeout 5 https://ifconfig.me || echo "127.0.0.1")
SERVER_IPV6=$(curl -s -6 --connect-timeout 5 https://api64.ipify.org || curl -s -6 --connect-timeout 5 https://icanhazip.com || echo "")
}

add_proxy_user() {
clear
echo -e "${CYAN}=========================${NC}"
echo -e "${GREEN}     CREATE NEW USER${NC}"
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

useradd --shell "$NOLOGIN_SHELL" -M "$username"
echo "$username:$password" | chpasswd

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

list_proxy_users() {
clear
echo -e "${CYAN}=========================${NC}"
echo -e "${GREEN}    PROXY USERS LIST${NC}"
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

delete_proxy_user() {
clear
echo -e "${CYAN}=========================${NC}"
echo -e "${RED}    DELETE PROXY USER${NC}"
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
        echo -e "${GREEN}$count)${NC}$user"
        temp_users[$count]="$user"
        count=$((count + 1))
    fi
done < "$USER_LIST_FILE"
echo "---------------------------"

local selection=""
read -p "Enter user index number to delete (or 'q' to cancel): " selection < /dev/tty

if [ "$selection" == "q" ] \vert{}\vert{} [ -z "$selection" ]; then
    echo -e "${YELLOW}Operation cancelled.${NC}"
    sleep 1.5
    return
fi

local target_user="${temp_users[$selection]}"

if [ -n "$target_user" ]; then
    userdel "$target_user"
    sed -i "/^$target_user:/d" "$USER_LIST_FILE"
    echo -e "${GREEN}User '$target_user' successfully deleted from server and database.${NC}"
else
    echo -e "${RED}Error: Invalid index selected!${NC}"
fi
sleep 2


}

if is_installed; then
echo -e "${GREEN}Dante Proxy is already installed and active. Entering management menu...${NC}"
sleep 1
else
echo -e "${YELLOW}Dante SOCKS5 Proxy not found or unconfigured. Starting setup...${NC}"
install_dante
fi

while true; do
clear
echo -e "${CYAN}====================================${NC}"
echo -e "${GREEN}      Dante SOCKS5 Proxy Manager${NC}"
echo -e "${CYAN}====================================${NC}"
echo -e "1) ${BLUE}Create New User${NC} (Random or Custom)"
echo -e "2) ${BLUE}Show All Users List${NC}"
echo -e "3) ${BLUE}Delete a Specific User${NC}"
echo -e "4) ${YELLOW}Change Proxy Port${NC}"
echo -e "5) ${YELLOW}Reinstall Proxy${NC}"
echo -e "6) ${RED}Exit${NC}"
echo -e "${CYAN}====================================${NC}"

main_choice=""
if ! read -p "Please select an option [1-6]: " main_choice < /dev/tty; then
    echo -e "${RED}Error: Input error occurred. Exiting...${NC}"
    exit 1
fi

case $main_choice in
    1) add_proxy_user ;;
    2) list_proxy_users ;;
    3) delete_proxy_user ;;
    4) change_proxy_port ;;
    5)
        confirm=""
        read -p "Are you sure you want to reinstall and reconfigure proxy? (y/n): " confirm < /dev/tty
        if [[ "$confirm" == "y" \vert{}\vert{} "$confirm" == "Y" ]]; then
            install_dante
        else
            echo -e "${YELLOW}Reinstallation cancelled.${NC}"
            sleep 1.5
        fi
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
