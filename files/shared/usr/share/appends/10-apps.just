# Fix broken Adwaita icons for Flatpak apps
fix-flatpak-adwaita:
     sudo gtk4-update-icon-cache -f /var/lib/flatpak/exports/share/icons/hicolor
     sudo gtk-update-icon-cache -f /var/lib/flatpak/exports/share/icons/hicolor

# Setup box
box:
     distrobox-assemble create --file https://raw.githubusercontent.com/askpng/box/refs/heads/main/box.ini
     distrobox enter box -- /usr/bin/boxit

# set junction as default for browsers
junction:
     xdg-settings set default-web-browser re.sonny.Junction.desktop

# install flameshot and grant screenshot permission
flameshot:
     flatpak install --noninteractive --assumeyes org.flameshot.Flameshot
     flatpak permission-set screenshot screenshot org.flameshot.Flameshot yes

# Scripts to initialize, configure, integrate & reset Waydroid
waydroid-local:
     #!/usr/bin/env bash
     set -e

     if [ "$OPTION" == "" ]; then
     echo "${bold}Waydroid utilities${normal}"
     PS3="Please select an option: "
     select OPTION in "Initialize Waydroid" "Configure Waydroid" "Enable fake touch" "Set as Nicole" "Install APKCombo installer and Material Files" "Logs, clean version" "Reset Waydroid (also removes waydroid-related files from user folder)"; do
          if [[ -n "$OPTION" ]]; then
               break
          else
               echo "Invalid option, please try again."
          fi
     done
     fi

     if [[ "${OPTION,,}" =~ ^init ]]; then
          sudo systemctl enable --now waydroid-container.service
          echo "Using community Github mirror over Sourceforge, which has abysmal speeds."
          sudo waydroid init -c https://akku1139.github.io/waydroid_ota/system -v https://akku1139.github.io/waydroid_ota/vendor
          sudo restorecon -R /var/lib/waydroid
          cp /usr/share/applications/waydroid-container-restart.desktop ~/.local/share/applications
          echo "Waydroid has been initialized. Before continuing, run 'waydroid session start' and ensure it is up and running well."

     elif [[ "${OPTION,,}" =~ ^configure ]]; then
          echo "IMPORTANT: It is recommended to use the waydroid-helper app over further using this script. To use waydroid-helper instead, exit this script and open the waydroid-helper app in the app drawer."     
          git clone https://github.com/casualsnek/waydroid_script.git --depth 1 /tmp/waydroid_script
          python3 -m venv /tmp/waydroid_script/venv
          source /tmp/waydroid_script/venv/bin/activate
          sudo /tmp/waydroid_script/venv/bin/pip install -r /tmp/waydroid_script/requirements.txt
          sudo /tmp/waydroid_script/venv/bin/python3 /tmp/waydroid_script/main.py
          deactivate
          sudo rm -rf /tmp/waydroid_script ~/.cache/waydroid_script

     elif [[ "${OPTION,,}" =~ ^enable ]]; then
          echo "Setting fake touch for Aniplex apps..."
          waydroid prop set persist.waydroid.fake_touch "com.aniplex.*"

     elif [[ "${OPTION,,}" =~ ^set ]]; then
          curl -L 'https://raw.githubusercontent.com/casualsnek/waydroid_script/refs/heads/main/scripts/nicole.sh' -o /tmp/nicole.sh
          chmod +x /tmp/nicole.sh
          sudo bash -c /tmp/nicole.sh
          rm -f /tmp/nicole.sh

     elif [[ "${OPTION,,}" =~ ^install ]]; then
          echo "Installing APKCombo Installer"
          curl -L "https://static.apkflash.com/files/com.apkcombo.app/apkcombo-installer.apk" -o /tmp/apkcombo-installer.apk
          waydroid app install /tmp/apkcombo-installer.apk
          echo "Installing Material Files"
          curl -L "https://f-droid.org/repo/me.zhanghai.android.files_39.apk" -o /tmp/material-files.apk
          waydroid app install /tmp/material-files.apk
          echo "Removing .APK files"
          rm /tmp/apkcombo-installer.apk /tmp/material-files.apk
          echo "Success!"

     elif [[ "${OPTION,,}" =~ ^logs ]]; then
          echo "Grabbing clean logs..."
          sudo waydroid logcat | grep -vi controller | grep -vi mantis | grep -vi gamepad | grep -v lowmemorykiller | grep -v libprocessgroup

     elif [[ "${OPTION,,}" =~ ^reset ]]; then
          waydroid session stop
          echo "Resetting Waydroid"
          bash -c 'sudo rm -rf /var/lib/waydroid /home/.waydroid ~/waydroid ~/.share/waydroid ~/.local/share/applications/*aydroid* ~/.local/share/waydroid'
          sudo systemctl disable --now waydroid-container.service
          echo "Waydroid has been reset! Re-initialize to get it back up and running."

     fi
# Backup the current Waydroid installation & setup as a .tar.gz in the current working directory
waydroid-backup:
    sudo waydroid session stop
    sudo tar -czf waydroid_backup_$(date +"%Y%m%d_%H%M%S").tar.gz \
    "$HOME/.local/share/waydroid" \
        "$HOME/sharedroid" \
        "/var/lib/waydroid"

# Restore the backed up Waydroid installation & setup from a specified file
waydroid-restore *filename:
    sudo systemctl stop waydroid-container.service	
    sudo rm -rf "$HOME/.local/share/waydroid/"* \
        "/var/lib/waydroid/"* \
        "/etc/waydroid-extra/images/"* \
        "$HOME/sharedroid/"*
    sudo tar -xzf {{filename}} -C /