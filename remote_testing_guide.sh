#!/bin/bash

# GoNAS Remote Testing Guide
# How to test NFS and SMB configurations from other computers

echo "================================================================"
echo "  GONAS REMOTE CONFIGURATION TESTING GUIDE"
echo "================================================================"
echo "Generated: $(date)"
echo

echo "🔍 CURRENT SERVER STATUS:"
echo "========================="
SERVER_IP=$(hostname -I | awk '{print $1}')
echo "• GoNAS Server IP: $SERVER_IP"
echo "• GoNAS Web Interface: http://$SERVER_IP:8080"
echo "• Server Hostname: $(hostname)"
echo

echo "📁 CURRENT NFS EXPORTS:"
echo "======================="
if [ -f "/etc/exports.d/gonas.exports" ]; then
    echo "✅ NFS exports file exists"
    echo "Exports configured:"
    cat /etc/exports.d/gonas.exports | grep -v '^#' | grep -v '^$'
else
    echo "❌ No NFS exports file found"
fi
echo

echo "💾 CURRENT SMB SHARES:"
echo "====================="
if [ -f "/etc/samba/smb.conf.d/gonas.conf" ]; then
    echo "✅ SMB config file exists"
    echo "Shares configured:"
    grep '^\[' /etc/samba/smb.conf.d/gonas.conf | tr -d '[]'
else
    echo "❌ No SMB config file found"
fi
echo

echo "🌐 TESTING FROM REMOTE COMPUTERS:"
echo "================================="
echo

echo "1️⃣  NFS TESTING:"
echo "==============="
echo "Prerequisites on client machine:"
echo "• Install NFS client: sudo apt-get install nfs-common"
echo "• Or on CentOS/RHEL: sudo yum install nfs-utils"
echo
echo "Test commands from client machine:"
echo "• Check available exports:"
echo "  showmount -e $SERVER_IP"
echo
echo "• Mount an NFS share:"
echo "  sudo mkdir -p /mnt/gonas-test"
echo "  sudo mount -t nfs $SERVER_IP:/path/to/share /mnt/gonas-test"
echo
echo "• Example mounts based on current config:"
while IFS= read -r line; do
    if [[ $line =~ ^([^[:space:]]+)[[:space:]]+(.*)$ ]]; then
        path="${BASH_REMATCH[1]}"
        echo "  sudo mount -t nfs $SERVER_IP:$path /mnt/gonas-$(basename $path)"
    fi
done < <(grep -v '^#' /etc/exports.d/gonas.exports | grep -v '^$' | head -3)
echo

echo "2️⃣  SMB TESTING:"
echo "==============="
echo "Prerequisites on client machine:"
echo "• Install SMB client: sudo apt-get install cifs-utils smbclient"
echo "• Or on Windows: SMB client built-in"
echo
echo "Test commands from client machine:"
echo "• List available shares:"
echo "  smbclient -L $SERVER_IP -N"
echo
echo "• Connect to a share:"
echo "  smbclient //$SERVER_IP/sharename -U username"
echo
echo "• Mount SMB share on Linux:"
echo "  sudo mkdir -p /mnt/smb-test"
echo "  sudo mount -t cifs //$SERVER_IP/sharename /mnt/smb-test -o username=user"
echo
echo "• Example connections based on current config:"
while IFS= read -r line; do
    if [[ $line =~ ^\[(.*)\]$ ]]; then
        share="${BASH_REMATCH[1]}"
        echo "  smbclient //$SERVER_IP/$share -U admin"
    fi
done < <(grep '^\[' /etc/samba/smb.conf.d/gonas.conf | head -3)
echo

echo "3️⃣  NETWORK CONNECTIVITY TESTING:"
echo "================================="
echo "From client machine, test basic connectivity:"
echo "• Ping test: ping $SERVER_IP"
echo "• Port tests:"
echo "  telnet $SERVER_IP 2049  # NFS"
echo "  telnet $SERVER_IP 445   # SMB"
echo "  telnet $SERVER_IP 8080  # GoNAS Web"
echo
echo "• Or use nmap: nmap -p 2049,445,8080 $SERVER_IP"
echo

echo "4️⃣  SERVICE STATUS VERIFICATION:"
echo "==============================="
echo "On the GoNAS server, check service status:"
echo "• NFS service: systemctl status nfs-kernel-server"
echo "• SMB service: systemctl status smbd"
echo "• Apply exports: sudo exportfs -ra"
echo "• Restart services if needed:"
echo "  sudo systemctl restart nfs-kernel-server"
echo "  sudo systemctl restart smbd"
echo

echo "5️⃣  WINDOWS CLIENT TESTING:"
echo "==========================="
echo "From Windows machine:"
echo "• Open File Explorer"
echo "• In address bar, type: \\\\$SERVER_IP"
echo "• Or map network drive: \\\\$SERVER_IP\\sharename"
echo "• Use credentials configured in SMB shares"
echo

echo "6️⃣  TROUBLESHOOTING:"
echo "==================="
echo "If connections fail, check:"
echo "• Firewall: sudo ufw allow 2049,445,111,20048/tcp"
echo "• Services running: systemctl status nfs-kernel-server smbd"
echo "• Exports applied: exportfs -v"
echo "• SMB config valid: testparm /etc/samba/smb.conf.d/gonas.conf"
echo "• Network connectivity: ping, telnet"
echo "• Client permissions: check user credentials"
echo

echo "================================================================"
echo "📋 QUICK TEST CHECKLIST FOR CLIENTS:"
echo "================================================================"
echo "□ Install NFS/SMB client software"
echo "□ Test network connectivity (ping $SERVER_IP)"
echo "□ Test port connectivity (telnet $SERVER_IP 2049, 445)"
echo "□ List available shares (showmount -e, smbclient -L)"
echo "□ Mount/connect to shares"
echo "□ Test read/write permissions"
echo "□ Verify user authentication"
echo
echo "================================================================"