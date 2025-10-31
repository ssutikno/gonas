#!/bin/bash

# GoNAS Remote Testing Script
# Run this script from a remote client machine to test GoNAS connectivity

set -e

# Configuration
GONAS_SERVER=""
GONAS_PORT="8080"
NFS_PORT="2049"
SMB_PORT="445"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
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

# Function to check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Function to check network connectivity
check_connectivity() {
    local server=$1
    local port=$2
    local service=$3
    
    if timeout 5 bash -c "</dev/tcp/$server/$port" 2>/dev/null; then
        print_status "OK" "$service ($port) is accessible"
        return 0
    else
        print_status "ERROR" "$service ($port) is not accessible"
        return 1
    fi
}

# Main function
main() {
    echo "================================================================"
    echo "  GONAS REMOTE CLIENT TESTING"
    echo "================================================================"
    
    # Get server IP if not provided
    if [[ -z "$GONAS_SERVER" ]]; then
        read -p "Enter GoNAS server IP address: " GONAS_SERVER
        if [[ -z "$GONAS_SERVER" ]]; then
            print_status "ERROR" "Server IP is required"
            exit 1
        fi
    fi
    
    print_status "INFO" "Testing connection to GoNAS server: $GONAS_SERVER"
    echo
    
    # Step 1: Basic connectivity
    echo "🔍 STEP 1: NETWORK CONNECTIVITY TEST"
    echo "===================================="
    
    # Ping test
    if ping -c 3 -W 3 "$GONAS_SERVER" >/dev/null 2>&1; then
        print_status "OK" "Server is reachable via ping"
    else
        print_status "WARNING" "Server doesn't respond to ping (might be blocked)"
    fi
    
    # Port connectivity tests
    check_connectivity "$GONAS_SERVER" "$GONAS_PORT" "GoNAS Web Interface"
    check_connectivity "$GONAS_SERVER" "$NFS_PORT" "NFS Service"
    check_connectivity "$GONAS_SERVER" "$SMB_PORT" "SMB Service"
    echo
    
    # Step 2: Web interface test
    echo "🌐 STEP 2: WEB INTERFACE TEST"
    echo "============================"
    
    if command_exists curl; then
        if curl -s --connect-timeout 10 "http://$GONAS_SERVER:$GONAS_PORT" >/dev/null; then
            print_status "OK" "GoNAS web interface is responding"
            print_status "INFO" "Access at: http://$GONAS_SERVER:$GONAS_PORT"
        else
            print_status "ERROR" "GoNAS web interface is not responding"
        fi
    else
        print_status "WARNING" "curl not available - install with: sudo apt-get install curl"
        print_status "INFO" "Try accessing: http://$GONAS_SERVER:$GONAS_PORT in your browser"
    fi
    echo
    
    # Step 3: NFS testing
    echo "🗂️  STEP 3: NFS TESTING"
    echo "======================"
    
    if command_exists showmount; then
        print_status "INFO" "Checking available NFS exports..."
        if showmount -e "$GONAS_SERVER" 2>/dev/null; then
            print_status "OK" "NFS exports are available"
        else
            print_status "ERROR" "No NFS exports found or service not available"
        fi
    else
        print_status "WARNING" "showmount not available - install with: sudo apt-get install nfs-common"
        print_status "INFO" "Would check exports with: showmount -e $GONAS_SERVER"
    fi
    
    # NFS mount test (requires sudo)
    if command_exists showmount && showmount -e "$GONAS_SERVER" >/dev/null 2>&1; then
        print_status "INFO" "To test NFS mounting, run as root:"
        echo "  sudo mkdir -p /mnt/gonas-test"
        echo "  sudo mount -t nfs $GONAS_SERVER:/path/to/share /mnt/gonas-test"
        echo "  ls -la /mnt/gonas-test/"
        echo "  sudo umount /mnt/gonas-test"
    fi
    echo
    
    # Step 4: SMB testing
    echo "💾 STEP 4: SMB TESTING"
    echo "====================="
    
    if command_exists smbclient; then
        print_status "INFO" "Checking available SMB shares..."
        if smbclient -L "$GONAS_SERVER" -N 2>/dev/null; then
            print_status "OK" "SMB shares are available"
        else
            print_status "WARNING" "SMB shares check failed (might require authentication)"
        fi
        
        print_status "INFO" "To test SMB access:"
        echo "  smbclient //$GONAS_SERVER/sharename -N"
        echo "  Or with authentication: smbclient //$GONAS_SERVER/sharename -U username"
    else
        print_status "WARNING" "smbclient not available - install with: sudo apt-get install smbclient"
        print_status "INFO" "Would list shares with: smbclient -L $GONAS_SERVER -N"
    fi
    echo
    
    # Step 5: Platform-specific instructions
    echo "🖥️  STEP 5: PLATFORM-SPECIFIC ACCESS"
    echo "===================================="
    
    print_status "INFO" "Linux/macOS file manager access:"
    echo "  NFS: nfs://$GONAS_SERVER/path/to/share"
    echo "  SMB: smb://$GONAS_SERVER/sharename"
    echo
    
    print_status "INFO" "Windows file explorer access:"
    echo "  SMB: \\\\$GONAS_SERVER\\sharename"
    echo "  Or map network drive to: \\\\$GONAS_SERVER"
    echo
    
    # Step 6: Required packages
    echo "📦 STEP 6: CLIENT REQUIREMENTS"
    echo "=============================="
    
    print_status "INFO" "Required packages for full NFS/SMB client support:"
    
    if command_exists apt-get; then
        echo "  Ubuntu/Debian:"
        echo "    sudo apt-get update"
        echo "    sudo apt-get install nfs-common cifs-utils smbclient"
    fi
    
    if command_exists yum; then
        echo "  RHEL/CentOS:"
        echo "    sudo yum install nfs-utils cifs-utils samba-client"
    fi
    
    if command_exists brew; then
        echo "  macOS (with Homebrew):"
        echo "    brew install samba"
    fi
    echo
    
    # Step 7: Troubleshooting
    echo "🔧 STEP 7: TROUBLESHOOTING"
    echo "=========================="
    
    print_status "INFO" "If you encounter issues:"
    echo "  1. Check firewall on both client and server"
    echo "  2. Verify GoNAS service is running: systemctl status gonas"
    echo "  3. Check NFS service: systemctl status nfs-kernel-server"
    echo "  4. Check SMB service: systemctl status smbd"
    echo "  5. Verify exports: showmount -e $GONAS_SERVER"
    echo "  6. Test basic connectivity: telnet $GONAS_SERVER $GONAS_PORT"
    echo
    
    print_status "OK" "Remote testing complete!"
    print_status "INFO" "GoNAS server: $GONAS_SERVER:$GONAS_PORT"
}

# Run main function
main "$@"