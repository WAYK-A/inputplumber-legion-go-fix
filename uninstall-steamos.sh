#!/usr/bin/env bash
# Full rollback of the Legion Go gyro fix on SteamOS
set -e

echo "==> Stopping the service"
sudo systemctl stop inputplumber.service 2>/dev/null || true

echo "==> Removing systemd override"
sudo rm -f /etc/systemd/system/inputplumber.service.d/override.conf
sudo rmdir /etc/systemd/system/inputplumber.service.d 2>/dev/null || true
sudo systemctl daemon-reload

echo "==> Removing config and udev rules"
sudo rm -f /etc/inputplumber/devices.d/50-legion_go.yaml
sudo rm -f /etc/udev/rules.d/99-inputplumber-device-setup.rules
sudo udevadm control --reload-rules
sudo udevadm trigger

echo "==> Removing fix files"
rm -rf "$HOME/legion-go-gyro-fix"

echo "==> Restarting stock inputplumber"
sudo systemctl restart inputplumber.service
sleep 2
systemctl status inputplumber.service --no-pager | head -5
echo "Rollback complete."
