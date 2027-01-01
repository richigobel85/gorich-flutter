set -euo pipefail
export PATH="$ANDROID_HOME/emulator:$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
pkg=com.gorich.qa.gorich_app
python3 tool/fixture.py
sudo chown "$(id -u)" /dev/kvm
sudo chmod u+rw /dev/kvm
df -h /
image='system-images;android-30;default;x86_64'
sdkmanager "platform-tools" "emulator" "$image" > /tmp/sdk-install.log
emulator -accel-check || true
adb start-server
for role in 0 1; do
  port=$((5554 + 2*role))
  echo no | avdmanager create avd --force --name "qa$role" --package "$image"
  emulator -avd "qa$role" -port "$port" -no-window -no-boot-anim -camera-back none -camera-front none -no-audio -no-snapshot -gpu swiftshader_indirect -memory 1536 -cores 2 >"emu$role.log" 2>&1 &
  pid=$!
  sleep 8
  kill -0 "$pid" || { cat "emu$role.log"; exit 1; }
  adb devices
done
for role in 0 1; do
  device="emulator-$((5554 + 2*role))"
  timeout 80 adb -s "$device" wait-for-device
  for n in {1..120}; do
    if [[ $(adb -s "$device" shell getprop sys.boot_completed | tr -d '\r') == 1 ]]; then break; fi
    sleep 2
  done
  adb -s "$device" shell getprop sys.boot_completed
done
