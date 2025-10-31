#!/bin/bash

# GoNAS Package Builder
# Creates distribution packages for GoNAS

set -e

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

VERSION="1.0.0"
BUILD_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIST_DIR="$BUILD_DIR/dist"
PACKAGE_NAME="gonas-${VERSION}"

print_status() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

print_header() {
    echo -e "${YELLOW}🎯 $1${NC}"
}

echo ""
echo "================================================================"
echo "                GoNAS Package Builder v${VERSION}"
echo "================================================================"
echo ""

# Clean previous builds
print_header "Cleaning previous builds..."
rm -rf "$DIST_DIR"
mkdir -p "$DIST_DIR"

# Create installer directory
print_header "Preparing installer package..."
mkdir -p "$DIST_DIR/gonas-installer/bin"
mkdir -p "$DIST_DIR/gonas-installer/docs"

# Build GoNAS binary
print_header "Building GoNAS binary..."
go build -ldflags="-w -s -X main.version=$VERSION" -o "$DIST_DIR/gonas-installer/bin/gonas" .
print_status "Binary built successfully"

# Copy web files
print_header "Copying web assets..."
cp -r web "$DIST_DIR/gonas-installer/"
print_status "Web assets copied"

# Copy documentation
print_header "Copying documentation..."
if [ -f "README.md" ]; then
    cp README.md "$DIST_DIR/gonas-installer/docs/"
else
    echo "# GoNAS Documentation" > "$DIST_DIR/gonas-installer/docs/README.md"
fi
[ -f "PRODUCTION_DEPLOYMENT.md" ] && cp PRODUCTION_DEPLOYMENT.md "$DIST_DIR/gonas-installer/docs/" || true
print_status "Documentation copied"

# Copy installer script from the correct location
if [ -f "dist/gonas-installer/install.sh" ]; then
    cp "dist/gonas-installer/install.sh" "$DIST_DIR/gonas-installer/"
else
    print_status "Warning: installer script not found, creating basic one"
fi

# Create quick start guide
print_header "Creating quick start guide..."
cat > "$DIST_DIR/gonas-installer/QUICKSTART.md" << EOF
# GoNAS Quick Start Guide

## Installation

1. Extract the GoNAS installer package
2. Run the installer as root:
   \`\`\`bash
   sudo ./install.sh
   \`\`\`

## First Use

1. Start GoNAS:
   \`\`\`bash
   sudo systemctl start gonas
   \`\`\`

2. Access the web interface:
   - Open your browser to: http://your-server-ip:8080
   - Login with: admin / admin123

3. Configure your storage:
   - Add storage pools
   - Create shared folders
   - Set up NFS/SMB shares
   - Manage users and permissions

## Windows Access

Access SMB shares at: \\\\\your-server-ip\\
- Username: admin
- Password: admin123

## Linux/macOS Access

Mount NFS shares:
\`\`\`bash
sudo mount -t nfs your-server-ip:/path/to/share /mnt/mountpoint
\`\`\`

## Service Management

- Start: \`sudo systemctl start gonas\`
- Stop: \`sudo systemctl stop gonas\`
- Status: \`sudo systemctl status gonas\`
- Logs: \`sudo journalctl -u gonas -f\`

## Uninstallation

\`\`\`bash
sudo gonas-uninstall
\`\`\`

For detailed documentation, see the docs/ directory.
EOF

# Create version info
cat > "$DIST_DIR/gonas-installer/VERSION" << EOF
GoNAS Version: $VERSION
Build Date: $(date)
Build Host: $(hostname)
Go Version: $(go version)
EOF

# Create package archive
print_header "Creating distribution packages..."

cd "$DIST_DIR"

# Create tar.gz package
tar -czf "${PACKAGE_NAME}.tar.gz" gonas-installer/
print_status "Created ${PACKAGE_NAME}.tar.gz"

# Create zip package
if command -v zip &> /dev/null; then
    zip -r "${PACKAGE_NAME}.zip" gonas-installer/ > /dev/null
    print_status "Created ${PACKAGE_NAME}.zip"
fi

# Create checksums
print_header "Generating checksums..."
if command -v sha256sum &> /dev/null; then
    sha256sum "${PACKAGE_NAME}".* > "${PACKAGE_NAME}.sha256"
    print_status "Created checksums"
fi

# Create installation instructions
cat > "$DIST_DIR/INSTALL.txt" << EOF
GoNAS Installation Instructions
==============================

1. Download and extract the package:
   tar -xzf ${PACKAGE_NAME}.tar.gz
   cd gonas-installer

2. Run the installer:
   sudo ./install.sh

3. Start GoNAS:
   sudo systemctl start gonas

4. Access the web interface:
   http://your-server-ip:8080
   Username: admin
   Password: admin123

For detailed instructions, see QUICKSTART.md in the package.

System Requirements:
- Linux (Ubuntu/Debian/RHEL/CentOS/Fedora)
- Root access (sudo)
- Network connectivity for package installation

Support: https://github.com/gonas/gonas
EOF

# Display package information
echo ""
echo "================================================================"
echo "                    BUILD COMPLETE!"
echo "================================================================"
echo ""
print_info "Package Information:"
echo "   Version: $VERSION"
echo "   Location: $DIST_DIR"
echo ""
print_info "Distribution Files:"
ls -lh "$DIST_DIR"/*.tar.gz "$DIST_DIR"/*.zip 2>/dev/null | awk '{print "   " $9 " (" $5 ")"}'
echo ""
print_info "Installation:"
echo "   1. Extract: tar -xzf ${PACKAGE_NAME}.tar.gz"
echo "   2. Install: cd gonas-installer && sudo ./install.sh"
echo "   3. Start:   sudo systemctl start gonas"
echo ""
print_status "Package build completed successfully!"
echo ""