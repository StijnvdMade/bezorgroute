#!/usr/bin/env bash
# Run on macOS only, with Xcode and CocoaPods installed.
set -euo pipefail
cd "$(dirname "$0")"
if [[ "$(uname)" != Darwin ]]; then echo 'iOS bouwen vereist macOS en Xcode.'; exit 1; fi
command -v flutter >/dev/null
command -v pod >/dev/null
if [[ ! -d ios/Runner ]]; then
  flutter create --platforms=ios --project-name bezorgroute --org nl.routehelper .
fi
rm -f test/widget_test.dart
# ML Kit 0.15.1 uses CocoaPods. Use a Flutter SDK with CocoaPods support.
if [[ ! -f ios/Podfile ]]; then
  flutter config --no-enable-swift-package-manager
  flutter create --platforms=ios --project-name bezorgroute --org nl.routehelper .
fi
if [[ ! -f ios/Podfile ]]; then
  echo 'Geen Podfile gegenereerd. Gebruik Flutter met CocoaPods-ondersteuning.'; exit 1
fi
python3 - <<'PY'
from pathlib import Path
import re
p=Path('ios/Podfile'); s=p.read_text()
if re.search(r"(?m)^\s*#?\s*platform :ios,.*$",s):
    s=re.sub(r"(?m)^\s*#?\s*platform :ios,.*$", "platform :ios, '18.4'", s, count=1)
else: s="platform :ios, '18.4'\n"+s
p.write_text(s)
p=Path('ios/Runner.xcodeproj/project.pbxproj');s=p.read_text();s=re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [\d.]+;', 'IPHONEOS_DEPLOYMENT_TARGET = 18.4;',s);p.write_text(s)
import plistlib
p=Path('ios/Runner/Info.plist');data=plistlib.loads(p.read_bytes());data.update({'CFBundleDisplayName':'BezorgRoute','NSCameraUsageDescription':'Maak een foto van je bezorglijst voor lokale tekstherkenning.','NSPhotoLibraryUsageDescription':'Selecteer foto’s van je bezorglijst voor lokale tekstherkenning.'});p.write_bytes(plistlib.dumps(data))
PY
flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test
(cd ios && pod install)
flutter build ios --debug --no-codesign
echo 'Open ios/Runner.xcworkspace in Xcode en stel signing/team in voor een echte iPhone.'
