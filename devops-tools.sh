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

ARCH="$(uname -m | sed -e 's/x86_64/amd64/' -e 's/aarch64$/arm64/')"
OS="$(uname | tr '[:upper:]' '[:lower:]')"
INSTALL_DIR="$HOME/ansible"
PYTHON="${PYTHON:-python3}"

VERSIONS=()
RESULTS=()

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

# ========= Functions ==========
get_versions() {
    curl -fsSL https://pypi.org/pypi/ansible/json |
        "$PYTHON" -c '
import json
import sys
from packaging.version import Version, InvalidVersion

data = json.load(sys.stdin)
versions = []

for version, files in data["releases"].items():
    try:
        parsed = Version(version)
        if (
            files
            and not parsed.is_prerelease
            and not parsed.is_devrelease
        ):
            versions.append((parsed, version))
    except InvalidVersion:
        continue

for _, version in sorted(versions, reverse=True):
    print(version)
'
}

install_ansible() {
    local VERSION="$1"
    local TARGET="$INSTALL_DIR/ansible-$VERSION"

    if [[ -d "$TARGET" ]]; then
        if ! Confirm "Environment already exists: $VERSION. Reinstall?" \
            "Reinstall" "Skip"; then
            Warning "Skipping Ansible $VERSION"
            RESULTS+=("SKIPPED Ansible $VERSION")
            return 0
        fi

        rm -rf "$TARGET"
    fi

    Info "Installing Ansible $VERSION..."

    if gum spin \
        --spinner meter \
        --title "Creating Python environment..." \
        --title.foreground "$PRIMARY" \
        --spinner.foreground "$WARNING" \
        -- "$PYTHON" -m venv "$TARGET"; then

        if gum spin \
            --spinner meter \
            --title "Upgrading pip..." \
            --title.foreground "$PRIMARY" \
            --spinner.foreground "$WARNING" \
            -- "$TARGET/bin/python" -m pip install --upgrade pip; then

            if gum spin \
                --spinner meter \
                --title "Installing Ansible $VERSION..." \
                --title.foreground "$PRIMARY" \
                --spinner.foreground "$WARNING" \
                -- "$TARGET/bin/python" -m pip install "ansible==$VERSION"; then

                Success "Ansible $VERSION installed successfully"
                RESULTS+=("SUCCESS Ansible $VERSION")
                return 0
            fi
        fi
    fi

    Warning "Failed to install Ansible $VERSION"
    RESULTS+=("FAILED Ansible $VERSION")
    return 1
}

# ---------------------------------------------------------------------------
# Ansible Roles
# ---------------------------------------------------------------------------
line

Title "INSTALL ANSIBLE ROLES"

ROLES_REPO="https://github.com/iliyaag/ansible.git"
ROLES_DIR="$HOME/ansible/roles"

if Confirm "Do you want to install Ansible roles?" "Install"; then

    if ! command -v git > /dev/null 2>&1; then
        Error "Git is not installed."
    fi

    Info "Fetching available Ansible roles..."

    TMP_DIR="$(mktemp -d)" \
        || Error "Failed to create temporary directory"

    (
        trap 'rm -rf "$TMP_DIR"' EXIT

        git clone \
            --depth=1 \
            --filter=blob:none \
            --sparse \
            "$ROLES_REPO" \
            "$TMP_DIR/repo" \
            || Error "Failed to clone Ansible repository"

        ROLE_LIST=$(git -C "$TMP_DIR/repo" \
            ls-tree -d --name-only HEAD:roles) \
            || Error "Failed to fetch available roles"

        if [[ -z "$ROLE_LIST" ]]; then
            Error "No Ansible roles found."
        fi

        mapfile -t AVAILABLE_ROLES <<< "$ROLE_LIST"

        Success "Available Ansible roles retrieved"

        line

        Info "Select the Ansible roles you want to install"
        Info "Use SPACE to select, ENTER to confirm"

        SELECTED_ROLES=$(printf '%s\n' "${AVAILABLE_ROLES[@]}" |
            gum choose \
                --no-limit \
                --header "Select Ansible roles to install" \
                --header.foreground="$PRIMARY" \
                --cursor.foreground="$SECONDARY" \
                --selected.foreground="$SUCCESS" \
                --cursor "❯ " \
                --selected-prefix "◉ " \
                --unselected-prefix "○ ") || SELECTED_ROLES=""

        if [[ -z "$SELECTED_ROLES" ]]; then
            Warning "No roles selected. Skipping installation."
            exit 0
        fi

        mapfile -t ROLES <<< "$SELECTED_ROLES"

        ROLE_PATHS=()

        for ROLE in "${ROLES[@]}"; do
            ROLE_PATHS+=("roles/$ROLE")
        done

        line

        Info "Downloading selected roles..."

        git -C "$TMP_DIR/repo" sparse-checkout set \
            "${ROLE_PATHS[@]}" \
            || Error "Failed to download selected roles"

        Success "Selected roles downloaded successfully"

        mkdir -p "$ROLES_DIR"

        INSTALLED=0
        FAILED=0
        SKIPPED=0

        for ROLE in "${ROLES[@]}"; do

            TARGET="$ROLES_DIR/$ROLE"

            if [[ -e "$TARGET" || -L "$TARGET" ]]; then
                if ! Confirm "Role already exists: $ROLE. Replace?" \
                    "Replace" "Skip"; then

                    Warning "Skipping $ROLE"
                    ((SKIPPED+=1))
                    continue
                fi

                rm -rf "$TARGET"
            fi

            Info "Installing role: $ROLE"

            if cp -a "$TMP_DIR/repo/roles/$ROLE" "$TARGET"; then
                Success "$ROLE installed successfully"
                ((INSTALLED+=1))
            else
                Warning "Failed to install $ROLE"
                ((FAILED+=1))
            fi

        done

        line

        Title "ANSIBLE ROLES INSTALLATION SUMMARY"

        Success "Installed: $INSTALLED"
        Info "Skipped: $SKIPPED"

        if ((FAILED > 0)); then
            Warning "Failed: $FAILED"
        else
            Success "Failed: 0"
        fi

        Info "Roles directory: $ROLES_DIR"

    )

else
    Info "Skipping Ansible roles installation"
fi

line










exit 0





# ========= Initialization ==========
Title "INSTALL DEVOPS TOOLS" "Ansible Environment Manager"

mkdir -p "$INSTALL_DIR"

Info "Operating system: $OS"
Info "Architecture: $ARCH"
Info "Installation directory: $INSTALL_DIR"
Info "Python interpreter: $PYTHON"

line

# ========= Dependency Check ==========
if ! command -v "$PYTHON" > /dev/null 2>&1; then
    Error "Python interpreter not found: $PYTHON"
fi

if ! command -v curl > /dev/null 2>&1; then
    Error "curl is not installed."
fi

if ! "$PYTHON" -c "import packaging" > /dev/null 2>&1; then
    Error "Python packaging module is missing. Install python3-packaging."
fi

# ========= Version Selection ==========
MODE=$(gum choose \
    --header "How would you like to install Ansible?" \
    --cursor.foreground "$PRIMARY" \
    --selected.foreground "$SUCCESS" \
    "Browse available versions" \
    "Enter custom version" \
    "Skip Ansible installation") || MODE="Skip Ansible installation"

case "$MODE" in

    "Browse available versions (multiple selection)")

        Info "Fetching versions from PyPI..."

        if ! VERSION_LIST=$(get_versions); then
            Error "Could not retrieve Ansible versions from PyPI."
        fi

        if [[ -z "$VERSION_LIST" ]]; then
            Error "No versions found."
        fi

        mapfile -t ALL_VERSIONS <<< "$VERSION_LIST"

        Info "Select one or more versions."
        Info "Use SPACE to select, ENTER to confirm."

        SELECTED=$(printf '%s\n' "${ALL_VERSIONS[@]}" |
            gum choose \
                --no-limit \
                --header "Select Ansible versions" \
                --header.foreground="$PRIMARY" \
                --cursor.foreground="$SECONDARY" \
                --selected.foreground="$SUCCESS" \
                --cursor "❯ " \
                --selected-prefix "◉ " \
                --unselected-prefix "○ " \
                --height 20)  || {
            Warning "Version selection cancelled."
            exit 0
        }

        if [[ -z "$SELECTED" ]]; then
            Warning "No versions selected. Exiting."
            exit 0
        fi

        mapfile -t VERSIONS <<< "$SELECTED"
        ;;

    "Enter custom version")

        CUSTOM=$(gum input \
            --placeholder "Example: 12.3.0" \
            --header "Enter Ansible version" \
            --prompt.foreground "$PRIMARY") || {
            Warning "Version entry cancelled."
            exit 0
        }

        if [[ -z "$CUSTOM" ]]; then
            Warning "No version entered. Exiting."
            exit 0
        fi

        if [[ ! "$CUSTOM" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
            Error "Invalid version format: $CUSTOM"
        fi

        VERSIONS=("$CUSTOM")
        ;;

    "Skip Ansible installation")
        Info "Skipping Ansible installation"
        ;;
esac

line

# ========= Installation Confirmation ==========
gum style \
    --foreground "$PRIMARY" \
    --bold \
    "Selected Ansible versions:"

printf '%s\n' "${VERSIONS[@]}" |
    gum format -t code

echo

if ! Confirm "Install ${#VERSIONS[@]} Ansible version(s)?" \
    "Install" "Cancel"; then
    Warning "Installation cancelled."
    exit 0
fi

line

# ========= Installation ==========
for VERSION in "${VERSIONS[@]}"; do
    install_ansible "$VERSION" || true
    line
done

# ========= Installation Summary ==========
gum style \
    --foreground "$PRIMARY" \
    --border double \
    --border-foreground "$WARNING" \
    --padding "1 3" \
    --bold \
    "INSTALLATION SUMMARY"

for RESULT in "${RESULTS[@]}"; do
    case "$RESULT" in
        SUCCESS*)
            Success "$RESULT"
            ;;
        FAILED*)
            gum style --foreground "$ERROR" "  ✖ $RESULT"
            ;;
        SKIPPED*)
            Warning "$RESULT"
            ;;
    esac
done

line

Info "Environments location: $INSTALL_DIR"

# ========= Activation Examples ==========
echo

gum style \
    --foreground "$SECONDARY" \
    --bold \
    "Activation examples:"

for VERSION in "${VERSIONS[@]}"; do
    if [[ -f "$INSTALL_DIR/ansible-$VERSION/bin/activate" ]]; then
        gum style \
            --foreground "$SUCCESS" \
            "  source ~/ansible/ansible-$VERSION/bin/activate"
    fi
done

echo
Success "Done!"

line

# ---------------------------------------------------------------------------
# Terraform
# ---------------------------------------------------------------------------
line

Title "INSTALL TERRAFORM"

if Confirm "Do you want to install Terraform?" "Install"; then

    Info "Installing Terraform prerequisites..."

    sudo apt install -y gnupg software-properties-common curl wget git \
        && Success "Terraform prerequisites installed successfully" \
        || Error "Terraform prerequisites failed to install"

    line

    Info "Adding HashiCorp GPG key..."

    wget -qO- https://apt.releases.hashicorp.com/gpg | \
        gpg --dearmor --yes | \
        sudo tee /usr/share/keyrings/hashicorp-archive-keyring.gpg \
        > /dev/null \
        && Success "HashiCorp GPG key added successfully" \
        || Error "Failed to add HashiCorp GPG key"

    line

    Info "Adding HashiCorp APT repository..."

    echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
https://apt.releases.hashicorp.com $(lsb_release -cs) main" | \
        sudo tee /etc/apt/sources.list.d/hashicorp.list \
        > /dev/null \
        && Success "HashiCorp repository added successfully" \
        || Error "Failed to add HashiCorp repository"

    line

    Info "Installing Terraform..."

    sudo apt update && \
    sudo apt install -y terraform \
        && Success "Terraform installed successfully" \
        || Error "Terraform failed to install"

    line

    Info "Verifying Terraform installation..."

    terraform -version \
        && Success "Terraform is working correctly" \
        || Error "Terraform is not working"

else
    Info "Skipping Terraform installation"
fi

# ---------------------------------------------------------------------------
# kubectl
# ---------------------------------------------------------------------------
line

Title "INSTALL KUBECTL"

if Confirm "Do you want to install kubectl?" "Install"; then

    Info "Fetching latest stable kubectl version..."

    KUBECTL_VERSION="$(curl -fsSL https://dl.k8s.io/release/stable.txt)" \
        || Error "Failed to fetch kubectl version"

    Info "kubectl version: $KUBECTL_VERSION"

    line

    Info "Downloading kubectl..."

    curl -fsSLO "https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/${OS}/${ARCH}/kubectl" \
        && Success "kubectl downloaded successfully" \
        || Error "kubectl download failed"

    line

    Info "Installing kubectl..."

    sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl \
        && Success "kubectl installed successfully" \
        || Error "kubectl failed to install"

    rm -f kubectl

    line

    Info "Verifying kubectl installation..."

    kubectl version --client \
        && Success "kubectl is working correctly" \
        || Error "kubectl is not working"

else
    Info "Skipping kubectl installation"
fi

# ---------------------------------------------------------------------------
# kubecolor
# ---------------------------------------------------------------------------
line

Title "INSTALL KUBECOLOR"

if Confirm "Do you want to install kubecolor?" "Install"; then

    Info "Fetching latest kubecolor version..."

    KUBECOLOR_VERSION="$(curl -fsSL \
        https://api.github.com/repos/kubecolor/kubecolor/releases/latest \
        | grep -Po '"tag_name": *"v\K[^"]+')" \
        || Error "Failed to fetch kubecolor version"

    Info "kubecolor version: $KUBECOLOR_VERSION"

    line

    Info "Downloading kubecolor..."

    TMP_DIR="$(mktemp -d)" \
        || Error "Failed to create temporary directory"

    curl -fsSL "https://github.com/kubecolor/kubecolor/releases/download/v${KUBECOLOR_VERSION}/kubecolor_${KUBECOLOR_VERSION}_${OS}_${ARCH}.tar.gz" \
        | tar -xz -C "${TMP_DIR}" \
        && Success "kubecolor downloaded successfully" \
        || { rm -rf "${TMP_DIR}"; Error "kubecolor download failed"; }

    line

    Info "Installing kubecolor..."

    sudo install -o root -g root -m 0755 "${TMP_DIR}/kubecolor" /usr/local/bin/kubecolor \
        && Success "kubecolor installed successfully" \
        || { rm -rf "${TMP_DIR}"; Error "kubecolor failed to install"; }

    rm -rf "${TMP_DIR}"

    line

    Info "Verifying kubecolor installation..."

    kubecolor --version \
        && Success "kubecolor is working correctly" \
        || Error "kubecolor is not working"

else
    Info "Skipping kubecolor installation"
fi

# ---------------------------------------------------------------------------
# krew (kubectl plugin manager)
# ---------------------------------------------------------------------------
Title "krew (kubectl plugin manager)"

if Confirm "Install krew?" "Install" "Skip"; then
  Info "Downloading krew..."

  (
    set -e
    TMP_DIR=$(mktemp -d)
    trap 'rm -rf "$TMP_DIR"' EXIT
    cd "$TMP_DIR"

    KREW="krew-${OS}_${ARCH}"

    curl -fsSLO "https://github.com/kubernetes-sigs/krew/releases/latest/download/${KREW}.tar.gz"
    tar zxf "${KREW}.tar.gz"
    ./"${KREW}" install krew
  ) || Error "krew failed to install"

  export PATH="${KREW_ROOT:-$HOME/.krew}/bin:$PATH"

  Success "krew installed successfully"

  # Persist krew PATH for bash and zsh (only once)
  Info "Configuring shell PATH..."

  for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
    [[ -f "$rc" ]] || continue

    if ! grep -q '.krew/bin' "$rc"; then
      echo 'export PATH="${KREW_ROOT:-$HOME/.krew}/bin:$PATH"' >> "$rc"
      Success "PATH added to $rc"
    else
      Info "krew PATH already configured in $rc"
    fi
  done

  # Verify installation
  if command -v kubectl-krew >/dev/null 2>&1; then
    Success "krew version: $(kubectl krew version | head -n 1)"
  else
    Error "krew installation verification failed"
  fi
else
  Warning "Skipping krew installation"
fi

line

# ---------------------------------------------------------------------------
# kubectl plugins via krew
# ---------------------------------------------------------------------------
Title "kubectl plugins via krew"

KREW_PLUGINS=(
  ctx               # switch contexts:      kubectl ctx
  ns                # switch namespaces:    kubectl ns
  neat              # clean YAML output:    kubectl get pod x -o yaml | kubectl neat
  tree              # ownership tree:       kubectl tree deploy x
  stern             # multi-pod log tail:   kubectl stern app
  view-secret       # decode secrets:       kubectl view-secret mysecret
  who-can           # RBAC lookup:          kubectl who-can get pods
  access-matrix     # RBAC matrix:          kubectl access-matrix
  resource-capacity # node req/limits:      kubectl resource-capacity
  df-pv             # PV disk usage:        kubectl df-pv
  images            # list images in use:   kubectl images
  node-shell        # shell on a node:      kubectl node-shell <node>
  explore           # fuzzy explain:        kubectl explore
)

if Confirm "Install kubectl plugins via krew?" "Install" "Skip"; then
  Info "Updating krew plugin index..."

  kubectl krew update || Error "krew index update failed"

  Success "krew plugin index updated"

  INSTALLED=0
  FAILED=0
  SKIPPED=0

  for plugin in "${KREW_PLUGINS[@]}"; do
    if kubectl krew list | grep -Fxq "$plugin"; then
      Info "$plugin is already installed"
      ((SKIPPED+=1))
      continue
    fi

    Info "Installing $plugin..."

    if kubectl krew install "$plugin"; then
      Success "$plugin installed successfully"
      ((INSTALLED+=1))
    else
      Warning "Failed to install $plugin"
      ((FAILED+=1))
    fi
  done

  line

  Title "krew Plugin Installation Summary"

  Success "Installed: $INSTALLED"
  Info "Already installed: $SKIPPED"

  if ((FAILED > 0)); then
    Warning "Failed: $FAILED"
  else
    Success "Failed: 0"
  fi

  line
else
  Warning "Skipping kubectl plugin installation"
fi

# ---------------------------------------------------------------------------
# kubectl plugins via krew
# ---------------------------------------------------------------------------
Title "kubectl plugins via krew"

KREW_PLUGINS=(
  ctx
  ns
  neat
  tree
  stern
  view-secret
  who-can
  access-matrix
  resource-capacity
  df-pv
  images
  node-shell
  explore
)

Info "Select the kubectl plugins you want to install"
Info "Use SPACE to select, ENTER to confirm"

SELECTED_PLUGINS=$(gum choose \
  --no-limit \
  --header "Select kubectl plugins to install" \
  --header.foreground="$PRIMARY" \
  --cursor.foreground="$SECONDARY" \
  --selected.foreground="$SUCCESS" \
  --cursor "❯ " \
  --selected-prefix "◉ " \
  --unselected-prefix "○ " \
  "${KREW_PLUGINS[@]}") || SELECTED_PLUGINS=""

if [[ -n "$SELECTED_PLUGINS" ]]; then
  Info "Updating krew plugin index..."

  kubectl krew update || Error "krew index update failed"

  Success "krew plugin index updated"

  while IFS= read -r plugin; do
    Info "Installing $plugin..."

    if kubectl krew install "$plugin"; then
      Success "$plugin installed successfully"
    else
      Warning "Failed to install $plugin"
    fi
  done <<< "$SELECTED_PLUGINS"

  Success "Selected kubectl plugins installed"
else
  Warning "No plugins selected, skipping installation"
fi

line

# ---------------------------------------------------------------------------
# MinIO Client (mc)
# ---------------------------------------------------------------------------
line

Title "INSTALL MINIO CLIENT"

if Confirm "Do you want to install MinIO Client?" "Install"; then

    if command -v mc >/dev/null 2>&1; then
        Warning "An mc command already exists: $(command -v mc)"

        if ! Confirm "Install MinIO Client as /usr/local/bin/mc?" \
            "Install" "Skip"; then
            Info "Skipping MinIO Client installation"
        else
            INSTALL_MC=true
        fi
    else
        INSTALL_MC=true
    fi

    if [[ "${INSTALL_MC:-false}" == true ]]; then
        Info "Downloading MinIO Client..."

        (
            set -e
            TMP_DIR=$(mktemp -d)
            trap 'rm -rf "$TMP_DIR"' EXIT

            curl -fsSL \
                "https://dl.min.io/client/mc/release/${OS}-${ARCH}/mc" \
                -o "$TMP_DIR/mc" || exit 1

            sudo install -o root -g root -m 0755 \
                "$TMP_DIR/mc" /usr/local/bin/mc || exit 1
        ) || Error "MinIO Client failed to install"

        Success "MinIO Client installed successfully"

        line

        Info "Verifying MinIO Client installation..."

        /usr/local/bin/mc --version \
            && Success "MinIO Client is working correctly" \
            || Error "MinIO Client is not working"
    fi

else
    Info "Skipping MinIO Client installation"
fi
