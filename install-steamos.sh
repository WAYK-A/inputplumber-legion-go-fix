#!/usr/bin/env bash
# SteamOS installer for the patched InputPlumber (Lenovo Legion Go gyro fix)
# Does NOT require 'steamos-readonly disable': the patched binary lives in the
# home partition and the stock service is redirected via a systemd override.
set -e

DIR="$(cd "$(dirname "$0")" && pwd)"
FIXDIR="$HOME/legion-go-gyro-fix"

echo "==> Copying fix files to $FIXDIR"
mkdir -p "$FIXDIR"
cp "$DIR/inputplumber" "$FIXDIR/inputplumber"
chmod 755 "$FIXDIR/inputplumber"
cp "$DIR/test-gyro.py" "$DIR/set-gyro-source.sh" "$FIXDIR/"
cp "$DIR/50-legion_go.yaml" "$DIR/99-inputplumber-device-setup.rules" "$FIXDIR/"

echo "==> Sanity-checking the binary"
"$FIXDIR/inputplumber" --version 2>/dev/null || true

echo "==> Installing device configuration"
sudo mkdir -p /etc/inputplumber/devices.d
sudo cp "$FIXDIR/50-legion_go.yaml" /etc/inputplumber/devices.d/50-legion_go.yaml

echo "==> Installing udev rules"
sudo cp "$FIXDIR/99-inputplumber-device-setup.rules" /etc/udev/rules.d/
sudo udevadm control --reload-rules
sudo udevadm trigger

echo "==> Redirecting inputplumber.service to the patched binary"
sudo mkdir -p /etc/systemd/system/inputplumber.service.d
sudo tee /etc/systemd/system/inputplumber.service.d/override.conf > /dev/null <<EOF
[Service]
ExecStart=
ExecStart=$FIXDIR/inputplumber
EOF

echo "==> Restarting the service"
sudo systemctl daemon-reload
sudo systemctl restart inputplumber.service
sleep 3
systemctl status inputplumber.service --no-pager | head -8

echo ""
echo "Done. Verify the gyroscope:"
echo "  1. python3 $FIXDIR/test-gyro.py   (Pitch/Yaw/Roll straight from the right controller)"
echo "  2. Steam -> Settings -> Controller -> Gyro Calibration (axes should be present)"
echo ""
echo "Rollback: bash $FIXDIR/uninstall-steamos.sh"
