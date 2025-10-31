#!/bin/bash

# GoNAS Installation Script
# Version: 1.0.0
# Network Attached Storage Management System

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Installation configuration
GONAS_USER="gonas"
GONAS_HOME="/opt/gonas"
GONAS_VERSION="1.0.0"
SERVICE_NAME="gonas"

# Print colored output
print_status() {
    local status=$1
    local message=$2
    case $status in
        "OK") echo -e "${GREEN}✅ $message${NC}" ;;
        "ERROR") echo -e "${RED}❌ $message${NC}" ;;
        "WARNING") echo -e "${YELLOW}⚠️  $message${NC}" ;;
        "INFO") echo -e "${BLUE}ℹ️  $message${NC}" ;;
        "HEADER") echo -e "${PURPLE}🎯 $message${NC}" ;;
        "STEP") echo -e "${CYAN}🔧 $message${NC}" ;;
    esac
}

# Check if running as root
check_root() {
    if [[ $EUID -ne 0 ]]; then
        print_status "ERROR" "This installer must be run as root (use sudo)"
        echo "Usage: sudo ./install.sh"
        exit 1
    fi
}

# Display banner
show_banner() {
    echo ""
    echo -e "${PURPLE}================================================================${NC}"
    echo -e "${PURPLE}                    GoNAS INSTALLER v${GONAS_VERSION}${NC}"
    echo -e "${PURPLE}              Network Attached Storage Management${NC}"
    echo -e "${PURPLE}================================================================${NC}"
    echo ""
}

# Detect OS and package manager
detect_os() {
    print_status "STEP" "Detecting operating system..."
    
    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
        OS=$NAME
        VERSION=$VERSION_ID
        
        if command -v apt-get &> /dev/null; then
            PKG_MANAGER="apt"
            INSTALL_CMD="apt-get install -y"
            UPDATE_CMD="apt-get update"
        elif command -v yum &> /dev/null; then
            PKG_MANAGER="yum"
            INSTALL_CMD="yum install -y"
            UPDATE_CMD="yum update"
        elif command -v dnf &> /dev/null; then
            PKG_MANAGER="dnf"
            INSTALL_CMD="dnf install -y"
            UPDATE_CMD="dnf update"
        else
            print_status "ERROR" "Unsupported package manager. This installer supports apt, yum, and dnf."
            exit 1
        fi
        
        print_status "OK" "Detected: $OS $VERSION"
        print_status "INFO" "Package manager: $PKG_MANAGER"
    else
        print_status "ERROR" "Cannot detect operating system"
        exit 1
    fi
}

# Install system dependencies
install_dependencies() {
    print_status "STEP" "Installing system dependencies..."
    
    $UPDATE_CMD
    
    # Common packages for all distributions
    local packages=""
    
    case $PKG_MANAGER in
        "apt")
            packages="nfs-kernel-server samba smbclient curl wget systemd"
            ;;
        "yum"|"dnf")
            packages="nfs-utils samba samba-client curl wget systemd"
            ;;
    esac
    
    print_status "INFO" "Installing packages: $packages"
    $INSTALL_CMD $packages
    
    print_status "OK" "System dependencies installed successfully"
}

# Create GoNAS user and directories
setup_user_and_directories() {
    print_status "STEP" "Setting up GoNAS user and directories..."
    
    # Create GoNAS user if it doesn't exist
    if ! id "$GONAS_USER" &>/dev/null; then
        useradd -r -d "$GONAS_HOME" -s /bin/false -c "GoNAS Service User" "$GONAS_USER"
        print_status "OK" "Created GoNAS service user"
    else
        print_status "INFO" "GoNAS user already exists"
    fi
    
    # Create directories
    mkdir -p "$GONAS_HOME"/{bin,web,data,logs}
    mkdir -p /etc/gonas
    mkdir -p /var/log/gonas
    
    # Set permissions
    chown -R "$GONAS_USER:$GONAS_USER" "$GONAS_HOME"
    chown -R "$GONAS_USER:$GONAS_USER" /var/log/gonas
    chmod 755 "$GONAS_HOME"
    chmod 755 /etc/gonas
    
    print_status "OK" "User and directories configured"
}

# Install GoNAS application
install_application() {
    print_status "STEP" "Installing GoNAS application..."
    
    # Copy binary
    cp bin/gonas "$GONAS_HOME/bin/"
    chmod +x "$GONAS_HOME/bin/gonas"
    
    # Copy web files
    cp -r web/* "$GONAS_HOME/web/"
    
    # Set ownership
    chown -R "$GONAS_USER:$GONAS_USER" "$GONAS_HOME"
    
    print_status "OK" "GoNAS application installed"
}

# Create systemd service
create_systemd_service() {
    print_status "STEP" "Creating systemd service..."
    
    cat > /etc/systemd/system/${SERVICE_NAME}.service << EOF
[Unit]
Description=GoNAS Network Attached Storage Management
Documentation=https://github.com/gonas/gonas
After=network.target nfs-kernel-server.service smbd.service
Wants=nfs-kernel-server.service smbd.service

[Service]
Type=simple
User=$GONAS_USER
Group=$GONAS_USER
WorkingDirectory=$GONAS_HOME
ExecStart=$GONAS_HOME/bin/gonas
ExecReload=/bin/kill -HUP \$MAINPID
Restart=always
RestartSec=10
StandardOutput=journal
StandardError=journal
SyslogIdentifier=gonas

# Security settings
NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=strict
ProtectHome=yes
ReadWritePaths=$GONAS_HOME /var/log/gonas /etc/exports.d /etc/samba/smb.conf.d /srv/nfs

# Environment variables
Environment=GONAS_HOME=$GONAS_HOME
Environment=GONAS_DB=$GONAS_HOME/data/gonas.db
Environment=PORT=8080

[Install]
WantedBy=multi-user.target
EOF

    # Configure sudoers for system integration
    cat > /etc/sudoers.d/gonas << EOF
# GoNAS system integration permissions
$GONAS_USER ALL=(ALL) NOPASSWD: /bin/systemctl reload nfs-kernel-server
$GONAS_USER ALL=(ALL) NOPASSWD: /bin/systemctl reload smbd
$GONAS_USER ALL=(ALL) NOPASSWD: /bin/systemctl restart nfs-kernel-server
$GONAS_USER ALL=(ALL) NOPASSWD: /bin/systemctl restart smbd
$GONAS_USER ALL=(ALL) NOPASSWD: /usr/sbin/exportfs -ra
$GONAS_USER ALL=(ALL) NOPASSWD: /bin/mkdir -p /srv/nfs/*
$GONAS_USER ALL=(ALL) NOPASSWD: /bin/chown * /srv/nfs/*
$GONAS_USER ALL=(ALL) NOPASSWD: /bin/chmod * /srv/nfs/*
$GONAS_USER ALL=(ALL) NOPASSWD: /usr/sbin/useradd *
$GONAS_USER ALL=(ALL) NOPASSWD: /usr/bin/smbpasswd *
EOF

    chmod 440 /etc/sudoers.d/gonas
    
    # Reload systemd
    systemctl daemon-reload
    
    print_status "OK" "Systemd service created"
}

# Configure firewall
configure_firewall() {
    print_status "STEP" "Configuring firewall..."
    
    # UFW (Ubuntu/Debian)
    if command -v ufw &> /dev/null; then
        ufw allow 8080/tcp comment 'GoNAS Web Interface' || true
        ufw allow 2049/tcp comment 'NFS Service' || true
        ufw allow 445/tcp comment 'SMB Service' || true
        ufw allow 111/tcp comment 'RPC Portmapper' || true
        ufw allow 139/tcp comment 'NetBIOS' || true
        print_status "OK" "UFW firewall configured"
    
    # firewalld (RHEL/CentOS/Fedora)
    elif command -v firewall-cmd &> /dev/null; then
        firewall-cmd --zone=public --add-port=8080/tcp --permanent || true
        firewall-cmd --zone=public --add-service=nfs --permanent || true
        firewall-cmd --zone=public --add-service=samba --permanent || true
        firewall-cmd --reload || true
        print_status "OK" "firewalld configured"
    
    # iptables (fallback)
    elif command -v iptables &> /dev/null; then
        iptables -A INPUT -p tcp --dport 8080 -j ACCEPT || true
        iptables -A INPUT -p tcp --dport 2049 -j ACCEPT || true
        iptables -A INPUT -p tcp --dport 445 -j ACCEPT || true
        iptables -A INPUT -p tcp --dport 111 -j ACCEPT || true
        iptables -A INPUT -p tcp --dport 139 -j ACCEPT || true
        print_status "OK" "iptables configured"
    else
        print_status "WARNING" "No firewall detected - please configure manually"
    fi
}

# Enable and start services
start_services() {
    print_status "STEP" "Starting and enabling services..."
    
    # Enable and start system services
    systemctl enable nfs-kernel-server || systemctl enable nfs-server || true
    systemctl enable smbd || true
    systemctl enable nmbd || true
    
    systemctl start nfs-kernel-server || systemctl start nfs-server || true
    systemctl start smbd || true
    systemctl start nmbd || true
    
    # Enable and start GoNAS
    systemctl enable $SERVICE_NAME
    
    print_status "OK" "Services configured"
}

# Create uninstaller
create_uninstaller() {
    print_status "STEP" "Creating uninstaller..."
    
    cat > /usr/local/bin/gonas-uninstall << 'EOF'
#!/bin/bash

# GoNAS Uninstaller

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${RED}GoNAS Uninstaller${NC}"
echo "This will completely remove GoNAS from your system."
read -p "Are you sure? [y/N]: " -n 1 -r
echo

if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Uninstallation cancelled."
    exit 0
fi

echo -e "${YELLOW}Stopping and disabling GoNAS service...${NC}"
systemctl stop gonas || true
systemctl disable gonas || true

echo -e "${YELLOW}Removing GoNAS files...${NC}"
rm -rf /opt/gonas
rm -f /etc/systemd/system/gonas.service
rm -f /etc/sudoers.d/gonas
rm -f /usr/local/bin/gonas-uninstall

echo -e "${YELLOW}Removing GoNAS user...${NC}"
userdel -r gonas 2>/dev/null || true

echo -e "${YELLOW}Reloading systemd...${NC}"
systemctl daemon-reload

echo -e "${GREEN}GoNAS has been successfully uninstalled.${NC}"
echo "Note: System packages (NFS, Samba) and firewall rules were not removed."
EOF

    chmod +x /usr/local/bin/gonas-uninstall
    print_status "OK" "Uninstaller created at /usr/local/bin/gonas-uninstall"
}

# Post-installation setup
post_install() {
    print_status "STEP" "Performing post-installation setup..."
    
    # Get system IP addresses
    local ip_addresses=$(ip route get 1.1.1.1 2>/dev/null | awk '{print $7}' | head -1)
    
    print_status "OK" "Installation completed successfully!"
    echo ""
    echo -e "${GREEN}================================================================${NC}"
    echo -e "${GREEN}                    INSTALLATION COMPLETE!${NC}"
    echo -e "${GREEN}================================================================${NC}"
    echo ""
    echo -e "${CYAN}🎯 GoNAS has been installed and configured${NC}"
    echo ""
    echo -e "${YELLOW}📋 Service Management:${NC}"
    echo "   Start GoNAS:    sudo systemctl start gonas"
    echo "   Stop GoNAS:     sudo systemctl stop gonas"
    echo "   Status:         sudo systemctl status gonas"
    echo "   Logs:           sudo journalctl -u gonas -f"
    echo ""
    echo -e "${YELLOW}🌐 Access Information:${NC}"
    echo "   Web Interface:  http://localhost:8080"
    if [[ -n "$ip_addresses" ]]; then
        echo "   Remote Access:  http://$ip_addresses:8080"
        echo "   Windows SMB:    \\\\$ip_addresses\\"
    fi
    echo ""
    echo -e "${YELLOW}🔑 Default Credentials:${NC}"
    echo "   Username: admin"
    echo "   Password: admin123"
    echo ""
    echo -e "${YELLOW}🗂️  File Sharing:${NC}"
    echo "   NFS Exports:    showmount -e localhost"
    echo "   SMB Shares:     smbclient -L localhost -N"
    echo ""
    echo -e "${YELLOW}🔧 Configuration:${NC}"
    echo "   Installation:   $GONAS_HOME"
    echo "   Configuration:  /etc/gonas"
    echo "   Logs:           /var/log/gonas"
    echo "   Database:       $GONAS_HOME/data/gonas.db"
    echo ""
    echo -e "${YELLOW}🗑️  Uninstallation:${NC}"
    echo "   Remove GoNAS:   sudo gonas-uninstall"
    echo ""
    echo -e "${GREEN}🚀 Start GoNAS now: sudo systemctl start gonas${NC}"
    echo ""
}

# Main installation function
main() {
    show_banner
    check_root
    detect_os
    install_dependencies
    setup_user_and_directories
    install_application
    create_systemd_service
    configure_firewall
    start_services
    create_uninstaller
    post_install
}

# Handle script interruption
trap 'echo -e "\n${RED}Installation interrupted!${NC}"; exit 1' INT TERM

# Run main installation
main "$@"