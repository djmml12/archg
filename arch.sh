#!/usr/bin/env bash
set -euo pipefail

# Configuración (edita si quieres otro nombre de usuario)
TARGET_USER="${SUDO_USER:-gamer}"
TARGET_HOME="/home/$TARGET_USER"

echo "Script de instalación para Arch (AMD BC-250) - KDE Plasma (X11/Wayland), Mesa y Steam"
echo "Usuario objetivo: $TARGET_USER"

# 0) Comprobar que somos root
if [[ "$(id -u)" -ne 0 ]]; then
  echo "Ejecuta este script como root (sudo -i ./instalar_juegos_amd.sh)"
  exit 1
fi

# 1) Actualizar sistema e instalar herramientas básicas
pacman -Syu --noconfirm

pacman -S --needed --noconfirm \
    base base-devel linux linux-headers git sudo vim curl wget

# 2) Habilitar multilib (necesario para Steam 32-bit)
if ! grep -q "^\[multilib\]" /etc/pacman.conf; then
  echo "Habilitando multilib en /etc/pacman.conf..."
  sed -i '/#\[multilib\]/,/#Include = \/etc\/pacman.d\/mirrorlist/ s/^#//' /etc/pacman.conf
  pacman -Syyu --noconfirm
fi

# 3) Paquetes gráficos fundamentales (Mesa, Vulkan, Xorg y Wayland soporte)
pacman -S --needed --noconfirm \
    mesa \
    vulkan-radeon lib32-vulkan-radeon \
    vulkan-icd-loader lib32-vulkan-icd-loader \
    lib32-mesa \
    libva-mesa-driver lib32-libva-mesa-driver \
    xf86-video-amdgpu \
    xorg-server xorg-apps xorg-xinit \
    wayland-wayland wayland-protocols \
    xdg-desktop-portal xdg-desktop-portal-kde \
    mesa-vdpau # opcional para algunos decodificadores

# 4) Paquetes KDE Plasma mínimos + Dolphin (elige Plasma y soporte Wayland/X11)
# Usamos grupos/paquetes que dan una sesión usable sin instalar todo KDE apps.
pacman -S --needed --noconfirm \
    plasma plasma-wayland-session plasma-desktop \
    kde-cli-tools \
    dolphin \
    konsole \
    kwin # gestor de ventanas (incluye soporte Wayland para Plasma)

# Nota: dependiendo de la versión de Plasma, puede existir el paquete 'plasma-x11-session' para X11.
# En sistemas Plasma 6.x algunas sesiones están separadas en paquetes; instalamos plasma para cubrir ambos casos.
# Si tu versión de Plasma tiene "plasma-x11-session" (Plasma 6.4+), puedes instalarlo también:
if pacman -Si plasma-x11-session &>/dev/null; then
  pacman -S --needed --noconfirm plasma-x11-session
fi

# 5) Gestor de sesión (SDDM) para elegir sesión (Wayland/X11) fácilmente
pacman -S --needed --noconfirm sddm

# Habilitar sddm al arranque
systemctl enable sddm.service

# 6) Audio: PipeWire (reemplaza PulseAudio), WirePlumber y utilidades ALSA
pacman -S --needed --noconfirm \
    pipewire pipewire-pulse pipewire-alsa \
    wireplumber \
    alsa-utils pavucontrol

# Habilitar servicios de PipeWire (no todos necesitan systemd enable; wireplumber normalmente se lanza por session)
systemctl --global enable pipewire.service || true
systemctl --global enable pipewire-pulse.service || true

# 7) Herramientas útiles para rendimiento en juegos
pacman -S --needed --noconfirm \
    steam lib32-steam \
    lib32-libpulse \
    vulkan-tools \
    gamemode gamemode-silent \
    mangohud

# 8) Crear usuario si no existe y añadir a grupos necesarios
if ! id "$TARGET_USER" &>/dev/null; then
  echo "Creando usuario $TARGET_USER..."
  useradd -m -G wheel,audio,video,optical,storage -s /bin/bash "$TARGET_USER"
  echo "Crea contraseña para $TARGET_USER"
  passwd "$TARGET_USER"
else
  echo "Usuario $TARGET_USER ya existe — asegurando grupos..."
  usermod -aG wheel,audio,video,optical,storage "$TARGET_USER"
fi

# 9) Sudoers: permitir uso de sudo para grupo wheel si no está activado
if ! grep -q "^%wheel ALL=(ALL) ALL" /etc/sudoers; then
  sed -i 's/^# %wheel ALL=(ALL) ALL/%wheel ALL=(ALL) ALL/' /etc/sudoers || true
fi

# 10) Instalación de protonup-qt (AUR) para instalar Proton-GE fácilmente (necesita base-devel)
# Vamos a clonar y hacer makepkg (no instalamos un helper AUR por defecto)
AUR_DIR="/tmp/aur_build"
rm -rf "$AUR_DIR"
mkdir -p "$AUR_DIR"
cd "$AUR_DIR"

echo "Construyendo protonup-qt desde AUR (requerirá compilar)..."
# Intentamos con git (AUR)
if command -v git &>/dev/null; then
  git clone https://aur.archlinux.org/protonup-qt.git || true
  cd protonup-qt || true
  # build as TARGET_USER (the PKGBUILD may try to use X)
  sudo -u "$TARGET_USER" makepkg -si --noconfirm || ( echo "Fallo makepkg protonup-qt, instala manualmente desde AUR" )
fi

# 11) Limpieza
cd /
rm -rf "$AUR_DIR"

# 12) Mensajes finales y recomendaciones
cat <<EOF

INSTALACIÓN COMPLETADA (parcialmente automatizada).

Recomendaciones finales:
- Reinicia el equipo: systemctl reboot
- En la pantalla de login (SDDM) en la esquina inferior izquierda podrás elegir "Plasma (Wayland)" o "Plasma (X11)" o la sesión que ofrezca tu Plasma/SDDM. Si no ves la opción X11, instala 'plasma-x11-session' (si está disponible) y reinicia SDDM. (Plasma 6.4+ separa las sesiones X11/Wayland en paquetes). :contentReference[oaicite:3]{index=3}
- Para usar Steam con librerías 32-bit: asegúrate de no tener conflictos y que multilib está habilitado (el script lo habilitó).
- Para instalar Proton GE desde protonup-qt: ejecuta protonup-qt como tu usuario (desde KDE o con `~/.local/bin/protonup-qt`) y añade la versión GE que quieras.
- Si necesitas soporte para captura de vídeo/decodificación instala paquetes adicionales como 'v4l2loopback' o codecs específicos.
- Si SDDM no te deja iniciar Wayland y falla, prueba GDM temporalmente para aislar (hay algunos bugs de SDDM/KWin en combos concretos de hardware/kernel). :contentReference[oaicite:4]{index=4}

Fuentes importantes:
- Mesa releases (última estable y notas): mesa3d.org. Mesa 25.3.3 publicado 2026-01-01. :contentReference[oaicite:5]{index=5}
- Arch package mesa (valor en repos oficiales). :contentReference[oaicite:6]{index=6}
- Cómo KDE/SDDM permite elegir sesión Wayland/X11 y consejos. :contentReference[oaicite:7]{index=7}

EOF

exit 0
