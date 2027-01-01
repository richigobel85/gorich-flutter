set -euo pipefail
flutter create --org com.gorich.qa --project-name gorich_app --platforms android .
rm -f test/widget_test.dart
python3 - <<'PY'
from pathlib import Path
p=Path('android/app/src/main/AndroidManifest.xml')
s=p.read_text().replace('android:label="gorich_app"', 'android:label="GoRich Uji"')
permissions=['INTERNET','ACCESS_NETWORK_STATE','ACCESS_WIFI_STATE','CHANGE_WIFI_MULTICAST_STATE']
tags=''.join('<uses-permission android:name="android.permission.'+v+'"/>\n' for v in permissions)
s=s.replace('<application',tags+'<application android:allowBackup="false" android:usesCleartextTraffic="true"',1)
p.write_text(s)
PY
flutter pub get
