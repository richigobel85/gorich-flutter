set -euo pipefail
export PATH="$ANDROID_HOME/emulator:$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
pkg=com.gorich.qa.gorich_app
python3 tool/fixture.py
sudo chown "$(id -u)" /dev/kvm
sudo chmod u+rw /dev/kvm
df -h /; emulator -version; emulator -accel-check
image='system-images;android-30;default;x86_64'
sdkmanager "emulator" "$image"
adb start-server
for role in 0 1; do
  port=$((5554 + 2*role))
  echo no | avdmanager create avd --force --name "qa$role" --package "$image"
  emulator -avd "qa$role" -port "$port" -no-window -no-metrics -no-boot-anim -camera-back none -camera-front none -no-audio -no-snapshot -gpu swiftshader -memory 1536 -cores 2 >"emu$role.log" 2>&1 &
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
  adb -s "$device" install -t build/app/outputs/flutter-apk/app-debug.apk
  adb -s "$device" shell run-as "$pkg" mkdir -p databases
  adb -s "$device" shell -T "run-as $pkg sh -c 'cat > databases/gorich_v1.db'" < "demo$role.db"
  adb -s "$device" logcat -c
done
wait_log(){
  for n in {1..100}; do
    adb -s "$1" logcat -d -s flutter > "$1.log"
    if grep -q QA_FAILURE "$1.log"; then cat "$1.log"; return 1; fi
    if grep -q "$2" "$1.log"; then grep QA_ "$1.log"; return; fi
    sleep 2
  done
  cat "$1.log"
  return 1
}
adb -s emulator-5554 shell am start -n "$pkg/.MainActivity"
wait_log emulator-5554 QA_PORT=
port=$(sed -n 's/.*QA_PORT=\([0-9]*\).*/\1/p' emulator-5554.log | tail -n 1)
adb -s emulator-5554 forward tcp:37999 tcp:"$port"
adb -s emulator-5556 reverse tcp:37999 tcp:37999
adb -s emulator-5556 shell am start -n "$pkg/.MainActivity"
wait_log emulator-5556 QA_CLIENT_OK
wait_log emulator-5554 QA_SERVER_OK
grep QA_REJECT_OK emulator-5556.log
