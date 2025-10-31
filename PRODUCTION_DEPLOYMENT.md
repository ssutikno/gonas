# GoNAS Production Deployment Guide

## Overview
GoNAS is now fully integrated with system NFS and SMB services and ready for production deployment. This guide covers security, networking, and best practices for a production environment.

## System Requirements
- Ubuntu/Debian Linux server
- Go 1.21+ (for building from source)
- NFS utilities: `nfs-kernel-server`, `nfs-common`
- SMB utilities: `samba`, `smbclient`
- Sudo privileges for system integration

## Network Configuration

### Required Ports
- **8080**: GoNAS Web Interface (HTTP)
- **2049**: NFS Service
- **445**: SMB Service
- **111**: RPC Portmapper (NFS)
- **139**: NetBIOS Session Service (SMB)

### Firewall Configuration
```bash
# UFW (Ubuntu Firewall)
sudo ufw allow 8080/tcp comment 'GoNAS Web Interface'
sudo ufw allow 2049/tcp comment 'NFS Service'
sudo ufw allow 445/tcp comment 'SMB Service'
sudo ufw allow 111/tcp comment 'RPC Portmapper'
sudo ufw allow 139/tcp comment 'NetBIOS'

# iptables (alternative)
sudo iptables -A INPUT -p tcp --dport 8080 -j ACCEPT
sudo iptables -A INPUT -p tcp --dport 2049 -j ACCEPT
sudo iptables -A INPUT -p tcp --dport 445 -j ACCEPT
sudo iptables -A INPUT -p tcp --dport 111 -j ACCEPT
sudo iptables -A INPUT -p tcp --dport 139 -j ACCEPT
```

## Security Considerations

### 1. Network Security
- **Restrict Access**: Configure NFS/SMB exports with specific IP ranges
- **VPN Access**: Consider VPN for remote access instead of exposing to internet
- **Network Segmentation**: Place GoNAS on isolated network segment

### 2. Authentication & Authorization
- **Strong Passwords**: Enforce strong password policies
- **Session Management**: Sessions expire after inactivity
- **Admin Privileges**: Limit admin access to trusted users
- **Guest Access**: Disable or restrict guest shares in production

### 3. File System Security
```bash
# Set appropriate permissions on shared directories
sudo chmod 755 /path/to/shared/directories
sudo chown -R gonas:gonas /path/to/shared/directories

# Secure the database
chmod 600 gonas.db
```

### 4. Service Security
```bash
# Run GoNAS as non-root user (with sudo capabilities for system sync)
sudo useradd -r -s /bin/false gonas
sudo usermod -aG sudo gonas

# Secure system configuration files
sudo chmod 640 /etc/exports.d/gonas.exports
sudo chmod 640 /etc/samba/smb.conf.d/gonas.conf
```

## Production Installation

### 1. System Preparation
```bash
# Update system
sudo apt update && sudo apt upgrade -y

# Install required packages
sudo apt install -y nfs-kernel-server samba golang-go build-essential

# Create service user
sudo useradd -r -d /opt/gonas -s /bin/false gonas
sudo mkdir -p /opt/gonas
sudo chown gonas:gonas /opt/gonas
```

### 2. Application Setup
```bash
# Clone and build GoNAS
git clone <repository-url> /opt/gonas/src
cd /opt/gonas/src
go mod tidy
go build -o /opt/gonas/gonas

# Set permissions
sudo chown -R gonas:gonas /opt/gonas
sudo chmod +x /opt/gonas/gonas

# Create systemd service
sudo tee /etc/systemd/system/gonas.service > /dev/null << 'EOF'
[Unit]
Description=GoNAS Network Attached Storage Management
After=network.target nfs-kernel-server.service smbd.service

[Service]
Type=simple
User=gonas
Group=gonas
WorkingDirectory=/opt/gonas
ExecStart=/opt/gonas/gonas
Restart=always
RestartSec=10
Environment=PORT=8080

[Install]
WantedBy=multi-user.target
EOF

# Enable and start service
sudo systemctl daemon-reload
sudo systemctl enable gonas
sudo systemctl start gonas
```

### 3. Sudoers Configuration
```bash
# Add GoNAS user to sudoers for system integration
sudo tee /etc/sudoers.d/gonas > /dev/null << 'EOF'
gonas ALL=(ALL) NOPASSWD: /bin/systemctl reload nfs-kernel-server
gonas ALL=(ALL) NOPASSWD: /bin/systemctl reload smbd
gonas ALL=(ALL) NOPASSWD: /usr/sbin/exportfs -ra
gonas ALL=(ALL) NOPASSWD: /bin/mkdir -p /srv/nfs/*
gonas ALL=(ALL) NOPASSWD: /bin/chown * /srv/nfs/*
gonas ALL=(ALL) NOPASSWD: /bin/chmod * /srv/nfs/*
EOF
```

## SSL/TLS Configuration (Recommended)

### Using Reverse Proxy (Nginx)
```nginx
server {
    listen 443 ssl http2;
    server_name your-domain.com;
    
    ssl_certificate /path/to/cert.pem;
    ssl_certificate_key /path/to/key.pem;
    
    location / {
        proxy_pass http://127.0.0.1:8080;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

## Monitoring & Logging

### Service Monitoring
```bash
# Check GoNAS status
sudo systemctl status gonas

# View logs
sudo journalctl -u gonas -f

# Monitor NFS/SMB services
sudo systemctl status nfs-kernel-server
sudo systemctl status smbd
```

### Log Rotation
```bash
# Create logrotate config
sudo tee /etc/logrotate.d/gonas > /dev/null << 'EOF'
/var/log/gonas/*.log {
    daily
    missingok
    rotate 52
    compress
    delaycompress
    notifempty
    create 644 gonas gonas
}
EOF
```

## Backup & Recovery

### Database Backup
```bash
# Create backup script
#!/bin/bash
BACKUP_DIR="/opt/gonas/backups"
DB_FILE="/opt/gonas/gonas.db"
DATE=$(date +%Y%m%d_%H%M%S)

mkdir -p "$BACKUP_DIR"
cp "$DB_FILE" "$BACKUP_DIR/gonas_backup_$DATE.db"

# Keep only last 30 backups
find "$BACKUP_DIR" -name "gonas_backup_*.db" -type f -mtime +30 -delete
```

### Configuration Backup
```bash
# Backup system configurations
sudo cp /etc/exports.d/gonas.exports /opt/gonas/backups/
sudo cp /etc/samba/smb.conf.d/gonas.conf /opt/gonas/backups/
```

## Performance Tuning

### NFS Performance
```bash
# Add to /etc/default/nfs-kernel-server
RPCNFSDCOUNT=16
RPCMOUNTDOPTS="--manage-gids"
```

### SMB Performance
```bash
# Add to /etc/samba/smb.conf
[global]
socket options = TCP_NODELAY IPTOS_LOWDELAY SO_RCVBUF=524288 SO_SNDBUF=524288
use sendfile = yes
aio read size = 16384
aio write size = 16384
```

## Client Configuration Examples

### Linux NFS Client
```bash
# Auto-mount in /etc/fstab
your-server.com:/srv/nfs/documents /mnt/documents nfs defaults,_netdev 0 0
```

### Windows SMB Client
```batch
# Map network drive
net use Z: \\your-server.com\documents /persistent:yes
```

### macOS Client
```bash
# Mount NFS
sudo mkdir -p /Volumes/gonas-documents
sudo mount -t nfs your-server.com:/srv/nfs/documents /Volumes/gonas-documents
```

## Troubleshooting

### Common Issues
1. **Permission Denied**: Check file/directory permissions and ownership
2. **Connection Refused**: Verify firewall settings and service status
3. **Export Not Found**: Check `/etc/exports.d/gonas.exports` and run `exportfs -ra`
4. **SMB Access Denied**: Verify Samba user accounts and share permissions

### Debug Commands
```bash
# NFS debugging
sudo exportfs -v
sudo rpcinfo -p
showmount -e localhost

# SMB debugging
sudo testparm
smbclient -L localhost -N
sudo pdbedit -L
```

## Support & Maintenance

### Regular Maintenance Tasks
- Monitor disk space usage
- Review and rotate logs
- Update system packages
- Backup database and configurations
- Test disaster recovery procedures

### Health Check Script
```bash
#!/bin/bash
# /opt/gonas/scripts/health-check.sh

echo "=== GoNAS Health Check ==="
echo "Service Status:"
systemctl is-active gonas
systemctl is-active nfs-kernel-server
systemctl is-active smbd

echo "Port Status:"
netstat -ln | grep -E ':(8080|2049|445|111) '

echo "Disk Usage:"
df -h /opt/gonas
df -h /srv/nfs
```

---

## Quick Start Checklist

- [ ] System packages installed
- [ ] GoNAS built and deployed
- [ ] Service user created with proper sudoers
- [ ] Systemd service configured and running
- [ ] Firewall ports opened
- [ ] SSL/TLS configured (optional but recommended)
- [ ] Backup procedures established
- [ ] Client access tested
- [ ] Monitoring configured

GoNAS is now ready for production use with full system integration!