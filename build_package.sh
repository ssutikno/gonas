#!/bin/bash

# GoNAS Build and Package Script
# Creates distribution packages for different platforms

set -e

# Configuration
VERSION="1.0.0"
BUILD_DIR="build"
DIST_DIR="dist"
APP_NAME="gonas"

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

print_status() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

# Clean previous builds
clean_build() {
    print_info "Cleaning previous builds..."
    rm -rf "$BUILD_DIR" "$DIST_DIR"
    mkdir -p "$BUILD_DIR" "$DIST_DIR"
}

# Build the application
build_app() {
    print_info "Building GoNAS application..."
    
    # Build for Linux x64
    GOOS=linux GOARCH=amd64 go build -ldflags "-X main.Version=$VERSION" -o "$BUILD_DIR/gonas-linux-amd64" .
    
    # Build for Linux ARM64 (for Raspberry Pi, etc.)
    GOOS=linux GOARCH=arm64 go build -ldflags "-X main.Version=$VERSION" -o "$BUILD_DIR/gonas-linux-arm64" .
    
    print_status "Application built successfully"
}

# Prepare distribution files
prepare_dist() {
    print_info "Preparing distribution files..."
    
    # Create distribution directories
    mkdir -p "$DIST_DIR"/{gonas-linux-amd64,gonas-linux-arm64}/{bin,web,config,docs}
    
    # Copy common files to both distributions
    for arch in gonas-linux-amd64 gonas-linux-arm64; do
        # Copy web files
        cp -r web/* "$DIST_DIR/$arch/web/"
        
        # Copy documentation
        cp README.md "$DIST_DIR/$arch/docs/" 2>/dev/null || echo "README.md not found"
        cp LICENSE "$DIST_DIR/$arch/docs/" 2>/dev/null || echo "LICENSE not found"
        cp PRODUCTION_DEPLOYMENT.md "$DIST_DIR/$arch/docs/" 2>/dev/null || echo "PRODUCTION_DEPLOYMENT.md not found"
        
        # Copy installation files  
        cp install.sh "$DIST_DIR/$arch/" 2>/dev/null || echo "install.sh will be created"
        
        # Create systemd service file
        cat > "$DIST_DIR/$arch/gonas.service" << 'EOF'
[Unit]
Description=GoNAS Network Attached Storage Management System
Documentation=https://github.com/your-repo/gonas
After=network.target nfs-kernel-server.service smbd.service
Wants=nfs-kernel-server.service smbd.service

[Service]
Type=simple
User=gonas
Group=gonas
WorkingDirectory=/opt/gonas
ExecStart=/opt/gonas/bin/gonas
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
ReadWritePaths=/opt/gonas /var/log/gonas /etc/exports.d /etc/samba/smb.conf.d

# Environment
Environment=GONAS_PORT=8080
Environment=GONAS_HOME=/opt/gonas
Environment=GONAS_DB=/opt/gonas/data/gonas.db

[Install]
WantedBy=multi-user.target
EOF
        
        # Create default config
        cat > "$DIST_DIR/$arch/config/gonas.conf" << 'EOF'
# GoNAS Configuration File
# Customize these settings as needed

# Web interface settings
PORT=8080
HOST=0.0.0.0

# Database settings
DB_PATH=/opt/gonas/data/gonas.db

# Logging settings
LOG_LEVEL=info
LOG_PATH=/var/log/gonas/gonas.log

# NFS settings
NFS_EXPORTS_PATH=/etc/exports.d/gonas.exports

# SMB settings
SMB_CONFIG_PATH=/etc/samba/smb.conf.d/gonas.conf
EOF
    done
    
    # Copy architecture-specific binaries
    cp "$BUILD_DIR/gonas-linux-amd64" "$DIST_DIR/gonas-linux-amd64/bin/gonas"
    cp "$BUILD_DIR/gonas-linux-arm64" "$DIST_DIR/gonas-linux-arm64/bin/gonas"
    
    # Make binaries executable
    chmod +x "$DIST_DIR/gonas-linux-amd64/bin/gonas"
    chmod +x "$DIST_DIR/gonas-linux-arm64/bin/gonas"
    
    print_status "Distribution files prepared"
}

# Create installation packages
create_packages() {
    print_info "Creating installation packages..."
    
    cd "$DIST_DIR"
    
    # Create tar.gz packages
    tar -czf "gonas-${VERSION}-linux-amd64.tar.gz" gonas-linux-amd64/
    tar -czf "gonas-${VERSION}-linux-arm64.tar.gz" gonas-linux-arm64/
    
    # Create checksums
    sha256sum *.tar.gz > checksums.txt
    
    cd ..
    
    print_status "Installation packages created"
}

# Create installation instructions
create_instructions() {
    print_info "Creating installation instructions..."
    
    cat > "$DIST_DIR/INSTALLATION.md" << 'EOF'
# GoNAS Installation Guide

## Quick Installation

### For x86_64 Systems (Most common)
```bash
# Download and extract
wget https://github.com/your-repo/gonas/releases/download/v1.0.0/gonas-1.0.0-linux-amd64.tar.gz
tar -xzf gonas-1.0.0-linux-amd64.tar.gz
cd gonas-linux-amd64

# Install (requires sudo)
sudo ./install.sh
```

### For ARM64 Systems (Raspberry Pi, etc.)
```bash
# Download and extract
wget https://github.com/your-repo/gonas/releases/download/v1.0.0/gonas-1.0.0-linux-arm64.tar.gz
tar -xzf gonas-1.0.0-linux-arm64.tar.gz
cd gonas-linux-arm64

# Install (requires sudo)
sudo ./install.sh
```

## What the installer does:

1. ✅ Installs required packages (nfs-kernel-server, samba, smbclient)
2. ✅ Creates GoNAS system user
3. ✅ Installs GoNAS files to /opt/gonas
4. ✅ Creates systemd service
5. ✅ Configures firewall rules
6. ✅ Sets up system integration (sudoers)
7. ✅ Starts and enables services

## After Installation

- **Web Interface**: http://your-server-ip:8080
- **Default Login**: admin / admin123
- **Service Control**: `sudo systemctl [start|stop|restart] gonas`
- **View Logs**: `sudo journalctl -u gonas -f`

## Manual Installation

If you prefer manual installation, see `docs/PRODUCTION_DEPLOYMENT.md`

## Uninstallation

```bash
sudo ./install.sh uninstall
```

## Verification

```bash
sudo ./install.sh verify
```

## Support

For issues and documentation, visit: https://github.com/your-repo/gonas
EOF
    
    print_status "Installation instructions created"
}

# Generate release notes
create_release_notes() {
    print_info "Creating release notes..."
    
    cat > "$DIST_DIR/RELEASE_NOTES.md" << EOF
# GoNAS v$VERSION Release Notes

## 🎉 What's New

### Complete Auto-Configuration
- **One-Command Setup**: Just run \`sudo ./install.sh\` and everything is configured automatically
- **Smart System Detection**: Automatically detects and configures Ubuntu, Debian, CentOS, RHEL, and Fedora
- **Dependency Management**: Automatically installs and configures NFS and SMB services

### Full System Integration
- **Real-time Sync**: Changes in web interface immediately update system services
- **NFS Support**: Complete NFS export management with live system updates
- **SMB/CIFS Support**: Full SMB share management with Windows compatibility
- **User Management**: Built-in user and group management with SMB authentication

### Production Ready
- **Systemd Service**: Complete service management with auto-start
- **Security**: Proper user isolation and minimal privileges
- **Logging**: Comprehensive logging with journald integration
- **Firewall**: Automatic firewall configuration

### Web Interface
- **Modern UI**: Clean, responsive Bootstrap 5 interface
- **Real-time Updates**: Live status updates and notifications
- **Complete Management**: Manage all aspects through web interface
- **Mobile Friendly**: Works on desktop, tablet, and mobile

## 📦 Installation Packages

- **Linux x86_64**: \`gonas-$VERSION-linux-amd64.tar.gz\`
- **Linux ARM64**: \`gonas-$VERSION-linux-arm64.tar.gz\` (Raspberry Pi compatible)

## 🔧 System Requirements

- Linux system (Ubuntu 18.04+, Debian 9+, CentOS 7+, RHEL 7+, Fedora 30+)
- Root/sudo access for installation
- 512MB RAM minimum (1GB recommended)
- 100MB disk space for application
- Network connectivity for package installation

## 🚀 Quick Start

1. Download the appropriate package for your architecture
2. Extract: \`tar -xzf gonas-$VERSION-linux-amd64.tar.gz\`
3. Install: \`sudo ./install.sh\`
4. Access: \`http://your-server-ip:8080\`
5. Login: \`admin\` / \`admin123\`

## 🔍 Verification

After installation, verify everything is working:
\`\`\`bash
sudo ./install.sh verify
\`\`\`

## 📖 Documentation

- Complete deployment guide: \`docs/PRODUCTION_DEPLOYMENT.md\`
- Installation guide: \`INSTALLATION.md\`
- Web interface screenshots and usage in main documentation

## 🔒 Security Notes

- Change default admin password after first login
- Configure firewall appropriately for your network
- Review and customize SMB/NFS export permissions
- Regular security updates recommended

## 🐛 Known Issues

- First startup may take 30-60 seconds as system services initialize
- Some Linux distributions may require manual firewall configuration
- ARM64 package tested primarily on Raspberry Pi OS

## 📞 Support

- GitHub Issues: https://github.com/your-repo/gonas/issues
- Documentation: https://github.com/your-repo/gonas/wiki
- Community: https://github.com/your-repo/gonas/discussions

---

**Full Changelog**: https://github.com/your-repo/gonas/compare/v0.9.0...v$VERSION
EOF
    
    print_status "Release notes created"
}

# Main build process
main() {
    echo ""
    echo "================================================================"
    echo "           GoNAS Build and Package Script v$VERSION"
    echo "================================================================"
    echo ""
    
    clean_build
    build_app
    prepare_dist
    create_packages
    create_instructions
    create_release_notes
    
    echo ""
    echo "================================================================"
    print_status "Build completed successfully!"
    echo "================================================================"
    echo ""
    print_info "Distribution packages created in: $DIST_DIR/"
    print_info "Packages:"
    ls -la "$DIST_DIR"/*.tar.gz
    echo ""
    print_info "Ready for distribution and deployment!"
}

# Run main function
main "$@"