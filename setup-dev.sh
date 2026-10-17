#!/usr/bin/env bash
#
# setup-dev.sh — Sets up a Python development environment on Ubuntu/Debian.
#
# Usage:
#   ./setup-dev.sh                 # install everything
#   ./setup-dev.sh --skip-zsh      # skip Zsh / Oh My Zsh / theme / font
#   ./setup-dev.sh --skip-vscode   # skip VS Code
#
# The script is idempotent: it can be run multiple times safely.

set -euo pipefail

# ----------------------------------------------------------------------------
# Configuration
# ----------------------------------------------------------------------------
INSTALL_ZSH=true
INSTALL_VSCODE=true

ZSH_DIR="$HOME/.oh-my-zsh"
ZSH_CUSTOM="${ZSH_CUSTOM:-$ZSH_DIR/custom}"
PYENV_ROOT="$HOME/.pyenv"

export DEBIAN_FRONTEND=noninteractive

# Packages required to build Python through pyenv
BUILD_PACKAGES=(
  git curl wget perl dkms
  build-essential gcc make llvm xz-utils
  default-libmysqlclient-dev libssl-dev zlib1g-dev libbz2-dev
  libreadline-dev libsqlite3-dev libncurses5-dev libncursesw5-dev
  tk-dev libffi-dev liblzma-dev python3-openssl
)

# ----------------------------------------------------------------------------
# Helper functions
# ----------------------------------------------------------------------------
log()  { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[warning]\033[0m %s\n' "$*"; }

apt_install() { sudo apt-get install -y "$@"; }

# Clone the repository, or update it if it already exists.
clone_or_update() {
  local url="$1" dest="$2"
  if [[ -d "$dest/.git" ]]; then
    git -C "$dest" pull --quiet --ff-only
  else
    git clone --depth=1 --quiet "$url" "$dest"
  fi
}

# Append a block to a file only if its marker is not already present.
append_once() {
  local file="$1" marker="$2" content="$3"
  touch "$file"
  grep -qF "$marker" "$file" || printf '\n%s\n' "$content" >> "$file"
}

parse_args() {
  for arg in "$@"; do
    case "$arg" in
      --skip-zsh)    INSTALL_ZSH=false ;;
      --skip-vscode) INSTALL_VSCODE=false ;;
      -h|--help)     sed -n '3,10p' "$0"; exit 0 ;;
      *) echo "Unknown option: $arg" >&2; exit 1 ;;
    esac
  done
}

# ----------------------------------------------------------------------------
# Steps
# ----------------------------------------------------------------------------
update_system() {
  log "Updating system packages"
  sudo apt-get update -y
  sudo apt-get upgrade -y
}

install_build_dependencies() {
  log "Installing build dependencies"
  apt_install "${BUILD_PACKAGES[@]}"
}

install_pyenv() {
  log "Installing pyenv"
  if [[ -d "$PYENV_ROOT" ]]; then
    echo "pyenv is already installed at $PYENV_ROOT — skipping."
  else
    curl -fsSL https://github.com/pyenv/pyenv-installer/raw/master/bin/pyenv-installer | bash
  fi
}

install_vscode() {
  log "Installing VS Code"
  if command -v code >/dev/null; then
    echo "VS Code is already installed — skipping."
    return
  fi

  apt_install wget gpg apt-transport-https
  wget -qO- https://packages.microsoft.com/keys/microsoft.asc \
    | gpg --dearmor \
    | sudo tee /usr/share/keyrings/microsoft.gpg >/dev/null

  echo "deb [arch=amd64,arm64,armhf signed-by=/usr/share/keyrings/microsoft.gpg] https://packages.microsoft.com/repos/code stable main" \
    | sudo tee /etc/apt/sources.list.d/vscode.list >/dev/null

  sudo apt-get update -y
  apt_install code
}

install_zsh_environment() {
  log "Installing Zsh"
  apt_install zsh fontconfig
  sudo chsh -s "$(command -v zsh)" "$USER"

  log "Installing Oh My Zsh"
  if [[ ! -d "$ZSH_DIR" ]]; then
    # RUNZSH=no  -> do not open a new shell in the middle of the script
    # CHSH=no    -> the default shell was already changed above
    RUNZSH=no CHSH=no KEEP_ZSHRC=yes \
      sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
  fi
  [[ -f "$HOME/.zshrc" ]] || cp "$ZSH_DIR/templates/zshrc.zsh-template" "$HOME/.zshrc"

  log "Installing Spaceship theme and plugins"
  clone_or_update https://github.com/spaceship-prompt/spaceship-prompt.git \
                  "$ZSH_CUSTOM/themes/spaceship-prompt"
  ln -sf "$ZSH_CUSTOM/themes/spaceship-prompt/spaceship.zsh-theme" \
         "$ZSH_CUSTOM/themes/spaceship.zsh-theme"

  clone_or_update https://github.com/zsh-users/zsh-autosuggestions \
                  "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
  clone_or_update https://github.com/zsh-users/zsh-syntax-highlighting.git \
                  "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"

  log "Configuring ~/.zshrc (theme and plugins)"
  sed -i 's/^ZSH_THEME=.*/ZSH_THEME="spaceship"/' "$HOME/.zshrc"
  sed -i 's/^plugins=.*/plugins=(git zsh-autosuggestions zsh-syntax-highlighting)/' "$HOME/.zshrc"

  log "Installing Ubuntu Mono Powerline font"
  mkdir -p "$HOME/.fonts"
  clone_or_update https://github.com/pdf/ubuntu-mono-powerline-ttf.git \
                  "$HOME/.fonts/ubuntu-mono-powerline-ttf"
  fc-cache -f
}

configure_pyenv_in_shells() {
  log "Configuring pyenv for Bash and Zsh"
  local snippet
  snippet=$(cat <<'SNIPPET'
# >>> pyenv >>>
export PYENV_ROOT="$HOME/.pyenv"
[[ -d "$PYENV_ROOT/bin" ]] && export PATH="$PYENV_ROOT/bin:$PATH"
eval "$(pyenv init -)"
# <<< pyenv <<<
SNIPPET
)
  append_once "$HOME/.bashrc" "# >>> pyenv >>>" "$snippet"
  [[ "$INSTALL_ZSH" == true ]] && append_once "$HOME/.zshrc" "# >>> pyenv >>>" "$snippet"
  return 0
}

# ----------------------------------------------------------------------------
# Main
# ----------------------------------------------------------------------------
main() {
  parse_args "$@"

  if [[ $EUID -eq 0 ]]; then
    echo "Do not run as root. Use your regular user (the script calls sudo when needed)." >&2
    exit 1
  fi

  update_system
  install_build_dependencies
  install_pyenv
  [[ "$INSTALL_VSCODE" == true ]] && install_vscode
  [[ "$INSTALL_ZSH"    == true ]] && install_zsh_environment
  configure_pyenv_in_shells

  log "Done! Reboot to apply all changes:  sudo reboot"
}

main "$@"
