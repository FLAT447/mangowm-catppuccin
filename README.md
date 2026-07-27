# MangoWM Cattppuccin Mocha

## 1. Установка репозиториев CachyOS

```bash
wget https://mirror.cachyos.org/cachyos-repo.tar.xz
tar xvf cachyos-repo.tar.xz
sudo cachyos-repo/cachyos-repo.sh
```

## 2. Установка пакетов

```bash
sudo pacman -S wofi mangowm paru fastfetch fish starship zoxide eza gtklock foot grim slurp hyprpicker swayidle helium-browser-bin telegram-desktop qt6ct udiskie awww cliphist ninja meson wl-clip-persist polkit-gnome nemo amberol fzf pavucontrol nwg-look mpv viewnior wget nano
paru -S urusai qtengine swaync-git tg-ws-proxy-bin
```
### Waybar
```bash
git clone https://github.com/Alexays/Waybar.git
cd Waybar/
meson setup build
ninja -C build install
```

## 3. Темы
```bash
git clone https://github.com/Fausto-Korpsvart/Catppuccin-GTK-Theme.git
cd Catppuccin-GTK-Theme/themes
chmod 777 install.sh && ./install.sh -a all -l 
cd ../icons/
sudo cp -r Catppuccin-Mocha-Alt2 /usr/share/icons
wget https://github.com/ful1e5/Bibata_Cursor/releases/download/v2.0.7/Bibata-Modern-Ice.tar.xz
tar -xf Bibata-Modern-Ice.tar.xz
sudo cp -r Bibata-Modern-Ice /usr/share/icons
gsettings set org.gnome.desktop.wm.preferences button-layout ':'
gsettings set org.gnome.desktop.interface icon-theme "'Catppuccin-Mocha'"
gsettings set org.gnome.desktop.interface gtk-theme "'Catppuccin-Rosewater-Dark'"
```

## 4. Конфиги
```bash
git clone https://github.com/FLAT447/mangowm-catppuccin.git
cd mangowm-catppuccin
cp -r configs/* ~/.config/
cd ~/.config
nano wlogout/style.css # замени flat на свой юзернейм
nano gtklock/style.css # замени flat на свой юзернейм
nano qt6ct/qt6ct.conf # замени flat на свой юзернейм
chmod 777 mango/scripts/osd.sh
```

## 5. Обои
```bash
cd ~/mangowm-catppuccin
mkdir -p Изображения/Wallpapers/
cp -r Walls/* ~/Изображения/Wallpapers/
```

## 5. Fish Shell
```bash
chsh -s /bin/fish
reboot
```
