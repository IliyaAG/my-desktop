#!/usr/bin/env bash

set -Eeuo pipefail

# ========= Variables ==========
PRIMARY="#8B5CF6"
SECONDARY="#06B6D4"
SUCCESS="#10B981"
WARNING="#F59E0B"
ERROR="#EF4444"
MUTED="#94A3B8"
WHITE="#F8FAFC"
ENV="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
LN="ln -fs"

# ========= Handlers ==========
Title() {
    gum style \
        --foreground "$PRIMARY" \
        --border-foreground "$WARNING" \
        --border double \
        --padding "1 3" \
        --margin "1 0" \
        --align center \
        --bold \
        "$@"
}

Error () {
    gum style --foreground "$ERROR" "  ✖  $*" >&2
    exit 1
}

Warning () {
    gum style --foreground "$WARNING" "  ⚠  $*"
}

Success() {
    gum style --foreground "$SUCCESS" "  ✔  $*"
}

Info () {
    gum style --foreground "$SECONDARY" "  ℹ  $*"
}

line() {
    gum style --foreground "$MUTED" "  ──────────────────────────────────────"
}

Confirm() {
    gum confirm "$1" \
        --affirmative "${2:-Yes}" \
        --negative "${3:-Skip}" \
        --prompt.foreground="$PRIMARY" \
        --selected.foreground=235 \
        --selected.background="$WARNING"
}

sudo apt update
sudo apt install -y gum || {
    echo -e "\033[0;31mFailed to install gum\033[0m" >&2
    exit 1
}

Title "DESKTOP SETUP" "Install Tools And Custom Environments"

Info Installing packages

sudo apt install $(gum choose --no-limit --header="Select packages" \
  --header.foreground="$PRIMARY" \
  --cursor.foreground="$SECONDARY" \
  --selected.foreground="$SUCCESS" \
  --cursor "❯ " \
  --selected-prefix "◉ " \
  --unselected-prefix "○ " \
    --selected=ncdu,python3-pip,python3-venv,curl,git,tmux,vim,eza,python3-full,xclip,zsh-autosuggestions,zsh-syntax-highlighting,vim-gtk3,ncal,gnupg,flameshot,kazam,vlc,aptitude,nload,aria2,make,perl,terminator,jcal,remmina,keepassxc,p7zip-full,rar,unrar,gnome-shell-extension-manager,ipython3,nodejs,xournalpp,bat,apt-transport-https,ca-certificates \
    python3-pip python3-venv curl git tmux vim eza python3-full xclip zsh-autosuggestions zsh-syntax-highlighting vim-gtk3 ncal gnupg flameshot kazam vlc aptitude nload aria2 make perl terminator jcal remmina keepassxc p7zip-full rar unrar gnome-shell-extension-manager ipython3 nodejs xournalpp ncdu bat apt-transport-https ca-certificates)

line

if Confirm "Do you want to install fzf?" "Install"; then
    rm -rf ~/.fzf && \
    git clone --depth 1 https://github.com/junegunn/fzf.git ~/.fzf && \
    ~/.fzf/install && Success "fzf installed successfully" \
    || Error "Failed to install fzf"
else
    Info "Skipping fzf installation"
fi

line

if Confirm "Do you want to install Oh My Zsh?" "Install"; then
    rm -rf ~/.oh-my-zsh && \
    yes | sh -c "$(curl -fsSL \
    https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" \
    && Success "Oh My Zsh installed successfully" \
    || Error "Failed to install Oh My Zsh"
else
    Info "Skipping Oh My Zsh installation"
fi

line

if Confirm "Do you want to set ZSH as the default shell?" "Set"; then
    chsh -s $(which zsh) \
    && Success "" \
    || Error "Failed"
else
    Info "Skipping"
fi

line

gum style --foreground "#8B5CF6" --padding "1 3" --margin "1 0" --align center \
    --bold "Installing Oh My Zsh Plugins"

gum spin --spinner meter --title "Installing zsh-autosuggestions..." \
    --title.foreground "#8B5CF6" --spinner.foreground "#F59E0B" \
    -- git clone https://github.com/zsh-users/zsh-autosuggestions \
    ${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins/zsh-autosuggestions \
    && Success "zsh-autosuggestions installed successfully" \
    || Error "Failed to install zsh-autosuggestions"

line

if Confirm "Do you want to install Vim plugins?" "Install"; then
    curl -fLo ~/.vim/autoload/plug.vim \
    --create-dirs https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim \
    && python3 -m venv ${HOME}/.vim/pyenv \
    && Success "Vim plugins installed successfully" \
    || Error "Failed to install Vim plugins"
else
    Info "Skipping Vim plugins installation"
fi

line

function linkfile {
    if [ -e "$2" ] || [ -L "$2" ]; then
        Confirm "Overwrite existing symlink/file: '$2'?" "Overwrite" \
            || return 0

        Warning "Overwriting: $2"
        # do dangerous stuff
    fi

    $LN "$1" "$2" && Success "Linked: $2" || Error "Failed to link: $2"
}

if Confirm "Do you want to update the .zshrc?" "Update"; then
    linkfile "${ENV}/zshrc" "${HOME}/.zshrc" || Error "Failed to update .zshrc"
else
    Info "Skipping .zshrc"
fi

line

if Confirm "Do you want to update the .zsh_aliases?" "Update"; then
    linkfile "${ENV}/zsh_aliases" "${HOME}/.zsh_aliases" || Error "Failed to update .zsh_aliases"
else
    Info "Skipping .zsh_aliases"
fi

line

if Confirm "Do you want to create .vimrc?" "Create"; then
    linkfile "${ENV}/vimrc" "${HOME}/.vimrc" &&
    vim +PlugInstall +qall &&
    Success "Vim plugins installed successfully" ||
    Error "Failed to update .vimrc"
else
    Info "Skipping .vimrc"
fi

line

if Confirm "Do you want to update tmux.conf?" "Update"; then
    linkfile "${ENV}/tmux.conf" "${HOME}/.tmux.conf" ||
    Error "Failed to update tmux.conf"
else
    Info "Skipping tmux.conf update"
fi

line

if Confirm "Do you want to set Vim as the default editor?" "Set"; then
    echo 'export EDITOR=/usr/bin/vim' | sudo tee /etc/profile.d/editor.sh \
        > /dev/null && Success "Vim set as the default editor" ||
        Error "Failed to set Vim as the default editor"
else
    Info "Skipping default editor configuration"
fi

line

if Confirm "Do you want to update the SSH config?" "Update"; then
    mkdir -p "${HOME}/.ssh/config.d" "${HOME}/.ssh/sshcontrolmasters" &&
    linkfile "${ENV}/sshconfig" "${HOME}/.ssh/config" &&
    Success "SSH configuration updated successfully" ||
    Error "Failed to update SSH config"
else
    Info "Skipping SSH configuration"
fi

line

if Confirm "Do you want to update the Terminator config and theme?" "Update"; then
    mkdir -p "${HOME}/.config/terminator" "${HOME}/.config/gtk-3.0" &&
    linkfile "${ENV}/terminatorconfig" "${HOME}/.config/terminator/config" &&
    linkfile "${ENV}/gtk.css" "${HOME}/.config/gtk-3.0/gtk.css" &&
    Success "Terminator configuration and theme updated successfully" ||
    Error "Failed to update Terminator configuration"
else
    Info "Skipping Terminator configuration"
fi

line

if Confirm "Do you want to enable passwordless switch from $USER to root?" "Enable"; then
    echo "$USER ALL=(ALL) NOPASSWD:ALL" | sudo tee "/etc/sudoers.d/$USER" \
        > /dev/null &&
    sudo chmod 0440 "/etc/sudoers.d/$USER" &&
    sudo visudo -cf "/etc/sudoers.d/$USER" &&
    Success "Passwordless sudo enabled for $USER" ||
    Error "Failed to configure passwordless sudo"
else
    Info "Skipping passwordless sudo configuration"
fi

line

# DevOps tools
if Confirm "Do you want to install DevOps tools?" "Install"; then
    bash "${ENV}/devops-tools.sh" &&
    Success "DevOps tools installed successfully" ||
    Error "Failed to install DevOps tools"
else
    Info "Skipping DevOps tools installation"
fi

line

# Reboot to apply changes
if Confirm "Do you want to reboot now?" "Reboot" "Cancel"; then
    Warning "Rebooting system..."
    sudo reboot || Error "Failed to reboot"
else
    Info "Skipping system reboot"
fi
