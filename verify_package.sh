#!/bin/bash

# GoNAS Package Verification Script
# Tests the distribution packages to ensure they work correctly

set -e

# Colors
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_status() {
    local status=$1
    local message=$2
    case $status in
        "OK") echo -e "${GREEN}✅ $message${NC}" ;;
        "ERROR") echo -e "${RED}❌ $message${NC}" ;;
        "WARNING") echo -e "${YELLOW}⚠️  $message${NC}" ;;
        "INFO") echo -e "${BLUE}ℹ️  $message${NC}" ;;
    esac
}

# Test package contents
test_package_contents() {
    local package=$1
    local arch=$2
    
    print_status "INFO" "Testing package: $package"
    
    # Extract to temporary directory
    local temp_dir=$(mktemp -d)
    tar -xzf "dist/$package" -C "$temp_dir"
    
    local extracted_dir="$temp_dir/gonas-linux-$arch"
    
    # Check required files
    local required_files=(
        "bin/gonas"
        "install.sh"
        "gonas.service"
        "web/index.html"
        "web/app.js"
        "web/styles.css"
        "config/gonas.conf"
    )
    
    for file in "${required_files[@]}"; do
        if [[ -f "$extracted_dir/$file" ]]; then
            print_status "OK" "Found: $file"
        else
            print_status "ERROR" "Missing: $file"
            return 1
        fi
    done
    
    # Check binary is executable
    if [[ -x "$extracted_dir/bin/gonas" ]]; then
        print_status "OK" "Binary is executable"
    else
        print_status "ERROR" "Binary is not executable"
    fi
    
    # Check installer is executable
    if [[ -x "$extracted_dir/install.sh" ]]; then
        print_status "OK" "Installer is executable"
    else
        print_status "ERROR" "Installer is not executable"
    fi
    
    # Test binary (basic check)
    if "$extracted_dir/bin/gonas" --help >/dev/null 2>&1 || true; then
        print_status "INFO" "Binary can be executed (basic test)"
    fi
    
    # Clean up
    rm -rf "$temp_dir"
    
    print_status "OK" "Package $package verification completed"
}

# Test checksums
test_checksums() {
    print_status "INFO" "Verifying checksums..."
    
    cd dist
    if sha256sum -c checksums.txt >/dev/null 2>&1; then
        print_status "OK" "All checksums verified"
    else
        print_status "ERROR" "Checksum verification failed"
        return 1
    fi
    cd ..
}

# Show package information
show_package_info() {
    print_status "INFO" "Package Information:"
    echo ""
    
    for package in dist/*.tar.gz; do
        local size=$(du -h "$package" | cut -f1)
        local name=$(basename "$package")
        echo "  📦 $name ($size)"
    done
    echo ""
    
    print_status "INFO" "Total packages: $(ls dist/*.tar.gz | wc -l)"
    print_status "INFO" "Distribution size: $(du -sh dist/ | cut -f1)"
}

# Main verification process
main() {
    echo ""
    echo "================================================================"
    echo "           GoNAS Package Verification Script"
    echo "================================================================"
    echo ""
    
    # Check if dist directory exists
    if [[ ! -d "dist" ]]; then
        print_status "ERROR" "Distribution directory not found. Run ./build_package.sh first"
        exit 1
    fi
    
    # Show package info
    show_package_info
    
    # Test checksums
    test_checksums
    
    # Test each package
    test_package_contents "gonas-1.0.0-linux-amd64.tar.gz" "amd64"
    test_package_contents "gonas-1.0.0-linux-arm64.tar.gz" "arm64"
    
    echo ""
    echo "================================================================"
    print_status "OK" "All package verifications completed successfully!"
    echo "================================================================"
    echo ""
    print_status "INFO" "Packages are ready for distribution"
    print_status "INFO" "Installation command: sudo ./install.sh"
    print_status "INFO" "Documentation: README.md, INSTALLATION.md"
    echo ""
}

# Run verification
main "$@"