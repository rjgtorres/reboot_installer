#!/bin/sh

# Generic Unix Installer Script with Configuration
# Supports: Debian, Red Hat (Fedora), Arch Linux
# Usage: sudo ./install.sh

set -e

# Color output for better readability
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo_info() {
    echo "${GREEN}[INFO]${NC} $1"
}

echo_error() {
    echo "${RED}[ERROR]${NC} $1"
}

echo_warn() {
    echo "${YELLOW}[WARN]${NC} $1"
}

echo_prompt() {
    echo "${BLUE}[PROMPT]${NC} $1"
}

# Detect the distribution
detect_distro() {
    if [ -f /etc/os-release ]; then
        . /etc/os-release
        OS=$ID
        echo_info "Detected OS: $OS"
    else
        echo_error "Could not detect operating system"
        exit 1
    fi
}

# Package list for all systems
PACKAGES="zsh
          git
          htop
          emacs
          cmake
          libtool
          g++
          gfortran
          sbcl
          yt-dlp
          mpv
          gnome-tweaks
          calibre
          gnucash
          steam"

# Debian-based systems (Ubuntu, Debian, Linux Mint, etc.)
install_debian() {
    echo_info "Installing packages for Debian-based system..."
    sudo apt-get update
    sudo apt-get install -y $PACKAGES
}

# Red Hat-based systems (Fedora, CentOS, RHEL, etc.)
install_redhat() {
    echo_info "Installing packages for Red Hat-based system..."
    sudo dnf update -y
    sudo dnf install -y $PACKAGES
}

# Arch-based systems (Arch Linux, Manjaro, EndeavourOS, etc.)
install_arch() {
    echo_info "Installing packages for Arch-based system..."
    sudo pacman -Syu --noconfirm
    sudo pacman -S --noconfirm $PACKAGES
}

# Configure Oh My Zsh
configure_zsh() {
    echo_info "Configuring Zsh with Oh My Zsh..."
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
    echo_info "Zsh configuration completed!"
}

# Configure Quicklisp for SBCL
configure_quicklisp() {
    echo_info "Installing and configuring Quicklisp for SBCL..."
    
    # Create temporary directory for quicklisp installation
    QUICKLISP_TEMP=$(mktemp -d)
    cd "$QUICKLISP_TEMP"
    
    # Download quicklisp.lisp
    echo_info "Downloading quicklisp.lisp..."
    curl -O https://beta.quicklisp.org/quicklisp.lisp
    
    # Download and verify signature (optional but recommended)
    echo_info "Downloading PGP signature..."
    curl -O https://beta.quicklisp.org/quicklisp.lisp.asc
    
    # Run SBCL to install Quicklisp non-interactively
    echo_info "Running SBCL to install Quicklisp..."
    sbcl --load quicklisp.lisp \
        --eval '(quicklisp-quickstart:install)' \
        --eval '(ql:add-to-init-file)' \
        --eval '(quit)'
    
    # Cleanup
    cd /
    rm -rf "$QUICKLISP_TEMP"
    
    echo_info "Quicklisp installation completed!"
}

# Generate SSH key and configure Git
configure_ssh_and_git() {
    echo_info "Setting up SSH key for GitHub..."
    
    SSH_DIR="$HOME/.ssh"
    SSH_KEY="$SSH_DIR/id_ed25519"
    
    # Create .ssh directory if it doesn't exist
    mkdir -p "$SSH_DIR"
    chmod 700 "$SSH_DIR"
    
    # Check if key already exists
    if [ -f "$SSH_KEY" ]; then
        echo_warn "SSH key already exists at $SSH_KEY"
        read -p "Do you want to overwrite it? (y/n) " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            echo_info "Using existing SSH key"
            return
        fi
    fi
    
    # Generate SSH key
    echo_prompt "Enter your email for SSH key (or press Enter for default):"
    read -r git_email
    git_email=${git_email:-"$(git config --global user.email)"}
    
    ssh-keygen -t ed25519 -C "$git_email" -f "$SSH_KEY" -N ""
    
    # Add SSH key to ssh-agent
    echo_info "Adding SSH key to ssh-agent..."
    eval "$(ssh-agent -s)"
    ssh-add "$SSH_KEY"
    
    # Display public key and copy to clipboard
    echo_info "Your SSH public key:"
    echo ""
    cat "$SSH_KEY.pub"
    echo ""
    
    # Copy to clipboard if xclip or xsel is available
    if command -v xclip &> /dev/null; then
        cat "$SSH_KEY.pub" | xclip -selection clipboard
        echo_info "Public key copied to clipboard!"
    elif command -v xsel &> /dev/null; then
        cat "$SSH_KEY.pub" | xsel --clipboard --input
        echo_info "Public key copied to clipboard!"
    else
        echo_warn "xclip or xsel not found. Please copy the key manually."
    fi
    
    echo_prompt "Please add the above SSH key to your GitHub account:"
    echo_prompt "1. Go to https://github.com/settings/keys"
    echo_prompt "2. Click 'New SSH key'"
    echo_prompt "3. Paste the key above"
    echo_prompt "Press Enter when you have added the key to GitHub..."
    read -r
    
    # Test SSH connection
    echo_info "Testing SSH connection to GitHub..."
    if ssh -T git@github.com 2>&1 | grep -q "successfully authenticated"; then
        echo_info "SSH connection to GitHub successful!"
    else
        echo_warn "Could not verify SSH connection. You may need to configure it manually."
    fi
}

# Clone dotfiles repository
clone_dotfiles() {
    echo_info "Cloning dotfiles repository..."
    
    echo_prompt "Enter your GitHub username:"
    read -r github_user
    
    DOTFILES_REPO="git@github.com:$github_user/emacs_configuration.git"
    EMACS_CONFIG_DIR="$HOME/.emacs.d"
    
    if [ -d "$EMACS_CONFIG_DIR" ]; then
        echo_warn "~/.emacs.d already exists"
        read -p "Do you want to overwrite it? (y/n) " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            rm -rf "$EMACS_CONFIG_DIR"
        else
            echo_info "Skipping dotfiles cloning"
            return
        fi
    fi
    
    echo_info "Cloning from $DOTFILES_REPO..."
    git clone --recurse-submodules -j8 "$DOTFILES_REPO" "$EMACS_CONFIG_DIR"
    
    echo_info "Dotfiles cloned successfully to $EMACS_CONFIG_DIR"
}

# Main installation logic
main() {
    detect_distro
    
    case "$OS" in
        debian|ubuntu|linuxmint|pop)
            install_debian
            ;;
        fedora|rhel|centos)
            install_redhat
            ;;
        arch|manjaro|endeavouros)
            install_arch
            ;;
        *)
            echo_error "Unsupported distribution: $OS"
            exit 1
            ;;
    esac
    
    # Configuration steps
    echo ""
    echo_info "=========================================="
    echo_info "Starting configuration steps..."
    echo_info "=========================================="
    echo ""
    
    # Zsh configuration
    read -p "Configure Zsh with Oh My Zsh? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        configure_zsh
    fi
    
    echo ""
    
    # Quicklisp configuration
    read -p "Configure Quicklisp for SBCL? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        configure_quicklisp
    fi
    
    echo ""
    
    # SSH and Git configuration
    read -p "Configure SSH and clone dotfiles? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        configure_ssh_and_git
        clone_dotfiles
    fi
    
    echo ""
    echo_info "=========================================="
    echo_info "Installation and configuration completed!"
    echo_info "=========================================="
}

# Check if running with sudo (only for package installation)
if [ "$EUID" -ne 0 ]; then
    echo_warn "Package installation requires root privileges"
    echo_info "Attempting to run with sudo..."
    sudo "$0"
    exit $?
fi

main
