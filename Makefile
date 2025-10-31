# GoNAS Makefile

VERSION ?= 1.0.0
BUILD_TIME := $(shell date -u '+%Y-%m-%d %H:%M:%S UTC')
BUILD_HOST := $(shell hostname)
GO_VERSION := $(shell go version | awk '{print $$3}')

# Build flags
LDFLAGS := -w -s -X 'main.version=$(VERSION)' -X 'main.buildTime=$(BUILD_TIME)' -X 'main.buildHost=$(BUILD_HOST)'

# Directories
BUILD_DIR := dist
INSTALLER_DIR := $(BUILD_DIR)/gonas-installer
BIN_DIR := $(INSTALLER_DIR)/bin
WEB_DIR := $(INSTALLER_DIR)/web
DOCS_DIR := $(INSTALLER_DIR)/docs

# Package names
PACKAGE_NAME := gonas-$(VERSION)
TARBALL := $(BUILD_DIR)/$(PACKAGE_NAME).tar.gz
ZIPFILE := $(BUILD_DIR)/$(PACKAGE_NAME).zip

.PHONY: all build clean package install test help

# Default target
all: package

# Build the GoNAS binary
build:
	@echo "Building GoNAS v$(VERSION)..."
	@mkdir -p $(BIN_DIR)
	go build -ldflags="$(LDFLAGS)" -o $(BIN_DIR)/gonas .
	@echo "✅ Build complete: $(BIN_DIR)/gonas"

# Prepare the installer package
prepare: build
	@echo "Preparing installer package..."
	@mkdir -p $(WEB_DIR) $(DOCS_DIR)
	
	# Copy web files
	cp -r web/* $(WEB_DIR)/
	
	# Copy documentation
	cp README.md $(DOCS_DIR)/ 2>/dev/null || echo "# GoNAS Documentation" > $(DOCS_DIR)/README.md
	cp PRODUCTION_DEPLOYMENT.md $(DOCS_DIR)/ 2>/dev/null || true
	
	# Copy installer script
	cp dist/gonas-installer/install.sh $(INSTALLER_DIR)/install.sh
	chmod +x $(INSTALLER_DIR)/install.sh
	
	# Create version file
	@echo "GoNAS Version: $(VERSION)" > $(INSTALLER_DIR)/VERSION
	@echo "Build Date: $(BUILD_TIME)" >> $(INSTALLER_DIR)/VERSION
	@echo "Build Host: $(BUILD_HOST)" >> $(INSTALLER_DIR)/VERSION
	@echo "Go Version: $(GO_VERSION)" >> $(INSTALLER_DIR)/VERSION
	
	# Create quick start guide
	@echo "Creating QUICKSTART.md..."
	@cat > $(INSTALLER_DIR)/QUICKSTART.md << 'EOF'
# GoNAS Quick Start Guide

## Installation
1. Extract package: `tar -xzf gonas-$(VERSION).tar.gz`
2. Run installer: `cd gonas-installer && sudo ./install.sh`
3. Start service: `sudo systemctl start gonas`
4. Access web UI: http://your-server-ip:8080 (admin/admin123)

## Windows Access
- File Explorer: \\your-server-ip\
- Username: admin, Password: admin123

## Service Management
- Start: `sudo systemctl start gonas`
- Stop: `sudo systemctl stop gonas`
- Status: `sudo systemctl status gonas`
- Logs: `sudo journalctl -u gonas -f`

## Uninstall
- Remove: `sudo gonas-uninstall`
EOF
	
	@echo "✅ Package preparation complete"

# Create distribution packages
package: prepare
	@echo "Creating distribution packages..."
	@cd $(BUILD_DIR) && \
	tar -czf $(PACKAGE_NAME).tar.gz gonas-installer/ && \
	echo "✅ Created $(PACKAGE_NAME).tar.gz"
	
	@if command -v zip >/dev/null 2>&1; then \
		cd $(BUILD_DIR) && \
		zip -r $(PACKAGE_NAME).zip gonas-installer/ >/dev/null && \
		echo "✅ Created $(PACKAGE_NAME).zip"; \
	fi
	
	@if command -v sha256sum >/dev/null 2>&1; then \
		cd $(BUILD_DIR) && \
		sha256sum $(PACKAGE_NAME).* > $(PACKAGE_NAME).sha256 && \
		echo "✅ Created checksums"; \
	fi
	
	@echo "Package information:"
	@ls -lh $(BUILD_DIR)/$(PACKAGE_NAME).* 2>/dev/null | awk '{print "   " $$9 " (" $$5 ")"}'

# Install GoNAS locally (for development)
install: build
	@echo "Installing GoNAS locally..."
	sudo ./$(INSTALLER_DIR)/install.sh

# Run tests
test:
	@echo "Running tests..."
	go test -v ./...

# Clean build artifacts
clean:
	@echo "Cleaning build artifacts..."
	rm -rf $(BUILD_DIR)
	go clean
	@echo "✅ Clean complete"

# Development server
dev:
	@echo "Starting GoNAS in development mode..."
	go run .

# Build for multiple architectures
build-all:
	@echo "Building for multiple architectures..."
	@mkdir -p $(BUILD_DIR)/binaries
	
	# Linux AMD64
	GOOS=linux GOARCH=amd64 go build -ldflags="$(LDFLAGS)" -o $(BUILD_DIR)/binaries/gonas-linux-amd64 .
	
	# Linux ARM64
	GOOS=linux GOARCH=arm64 go build -ldflags="$(LDFLAGS)" -o $(BUILD_DIR)/binaries/gonas-linux-arm64 .
	
	# Linux ARM
	GOOS=linux GOARCH=arm go build -ldflags="$(LDFLAGS)" -o $(BUILD_DIR)/binaries/gonas-linux-arm .
	
	@echo "✅ Multi-architecture build complete"
	@ls -lh $(BUILD_DIR)/binaries/

# Show help
help:
	@echo "GoNAS Build System"
	@echo ""
	@echo "Available targets:"
	@echo "  all       - Build and package (default)"
	@echo "  build     - Build GoNAS binary"
	@echo "  prepare   - Prepare installer package"
	@echo "  package   - Create distribution packages"
	@echo "  install   - Install GoNAS locally"
	@echo "  test      - Run tests"
	@echo "  clean     - Clean build artifacts"
	@echo "  dev       - Start development server"
	@echo "  build-all - Build for multiple architectures"
	@echo "  help      - Show this help"
	@echo ""
	@echo "Variables:"
	@echo "  VERSION   - Package version (default: $(VERSION))"
	@echo ""
	@echo "Examples:"
	@echo "  make                    # Build and package"
	@echo "  make VERSION=1.1.0      # Build specific version"
	@echo "  make clean build        # Clean and build"
	@echo "  make dev                # Start development server"